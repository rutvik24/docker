resource "random_id" "suffix" {
  byte_length = 4
}

resource "google_project" "this" {
  name            = var.project_name
  project_id      = "${var.project_name}-${random_id.suffix.hex}"
  billing_account = var.billing_account

  # No default VPC with its permissive default firewall rules.
  auto_create_network = false
}

resource "google_project_service" "base" {
  for_each = toset([
    "serviceusage.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "storage.googleapis.com",
    "billingbudgets.googleapis.com",
  ])

  project            = google_project.this.project_id
  service            = each.value
  disable_on_destroy = false
}

# Private, versioned bucket for the main stage's state.
resource "google_storage_bucket" "state" {
  name                        = "${google_project.this.project_id}-tfstate"
  project                     = google_project.this.project_id
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = true
  }

  depends_on = [google_project_service.base]
}

# Hand the results to the main stage.
resource "local_file" "backend" {
  filename        = "${path.module}/../tofu/backend.hcl"
  content         = "bucket = \"${google_storage_bucket.state.name}\"\n"
  file_permission = "0600"
}

resource "local_file" "project" {
  filename        = "${path.module}/../tofu/project.auto.tfvars"
  content         = "project_id = \"${google_project.this.project_id}\"\n"
  file_permission = "0600"
}
