output "static_ip" {
  description = "Create a DNS A record: <domain> -> this IP"
  value       = google_compute_address.ip.address
}

output "doh_url" {
  description = "Use this URL in your devices (contains the secret)"
  value       = "https://${var.domain}/dns-query/${random_password.doh.result}"
  sensitive   = true
}

output "ssh_admin_tunnel" {
  description = "Opens the AdGuard admin UI at http://localhost:3000"
  value       = "gcloud compute ssh ${google_compute_instance.dns.name} --zone ${var.zone} --tunnel-through-iap -- -L 3000:localhost:3000"
}
