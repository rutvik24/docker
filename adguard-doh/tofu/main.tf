locals {
  compose_yaml = file("${path.module}/../compose.yaml")
  caddyfile    = file("${path.module}/../Caddyfile")

  apis = [
    "compute.googleapis.com",
    "secretmanager.googleapis.com",
    "iap.googleapis.com",
  ]
}

resource "google_project_service" "apis" {
  for_each           = toset(local.apis)
  service            = each.value
  disable_on_destroy = false
}

# --- Cost alert: emails billing admins at 50% / 100% ----------------------

data "google_project" "this" {
  project_id = var.project_id
}

resource "google_billing_budget" "alert" {
  billing_account = var.billing_account
  display_name    = "adguard-doh"

  budget_filter {
    projects = ["projects/${data.google_project.this.number}"]
  }

  amount {
    specified_amount {
      units = tostring(var.budget_amount)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
  }

  threshold_rules {
    threshold_percent = 1.0
  }
}

# --- Network: dedicated VPC, default-deny ingress -------------------------

resource "google_compute_network" "vpc" {
  name                    = "doh-vpc"
  auto_create_subnetworks = false
  depends_on              = [google_project_service.apis]
}

resource "google_compute_subnetwork" "subnet" {
  name                     = "doh-subnet"
  network                  = google_compute_network.vpc.id
  region                   = var.region
  ip_cidr_range            = "10.10.0.0/24"
  private_ip_google_access = true
}

# Only HTTPS is public. Caddy serves nothing but the secret DoH path.
resource "google_compute_firewall" "allow_https" {
  name          = "doh-allow-https"
  network       = google_compute_network.vpc.name
  direction     = "INGRESS"
  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["doh"]

  allow {
    protocol = "tcp"
    ports    = ["443"]
  }
}

# SSH only through Identity-Aware Proxy (no public port 22).
resource "google_compute_firewall" "allow_iap_ssh" {
  name          = "doh-allow-iap-ssh"
  network       = google_compute_network.vpc.name
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["doh"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_address" "ip" {
  name         = "doh-ip"
  region       = var.region
  address_type = "EXTERNAL"
  depends_on   = [google_project_service.apis]
}

# --- Secret: DoH path / AdGuard client ID ---------------------------------

resource "random_password" "doh" {
  length  = 32
  special = false
}

resource "google_secret_manager_secret" "doh" {
  secret_id = "doh-path-secret"

  replication {
    auto {}
  }

  depends_on = [google_project_service.apis]
}

resource "google_secret_manager_secret_version" "doh" {
  secret      = google_secret_manager_secret.doh.id
  secret_data = random_password.doh.result
}

# --- Identity: VM can read exactly one secret, nothing else ---------------

resource "google_service_account" "vm" {
  account_id   = "doh-vm"
  display_name = "DoH VM (least privilege)"
}

resource "google_secret_manager_secret_iam_member" "vm_reads_secret" {
  secret_id = google_secret_manager_secret.doh.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.vm.email}"
}

# --- VM -------------------------------------------------------------------

resource "google_compute_instance" "dns" {
  name         = "doh-vm"
  machine_type = "e2-micro"
  zone         = var.zone
  tags         = ["doh"]

  allow_stopping_for_update = true

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 30
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.subnet.id

    access_config {
      nat_ip = google_compute_address.ip.address
    }
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  service_account {
    email  = google_service_account.vm.email
    scopes = ["cloud-platform"]
  }

  metadata = {
    enable-oslogin         = "TRUE"
    block-project-ssh-keys = "TRUE"
    serial-port-enable     = "FALSE"
  }

  metadata_startup_script = templatefile("${path.module}/startup.sh.tftpl", {
    project_id = var.project_id
    secret_id  = google_secret_manager_secret.doh.secret_id
    domain     = var.domain
    acme_email = var.acme_email

    compose_yaml = local.compose_yaml
    caddyfile    = local.caddyfile
  })

  depends_on = [
    google_secret_manager_secret_version.doh,
    google_secret_manager_secret_iam_member.vm_reads_secret,
  ]
}
