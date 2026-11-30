variable "project_id" {
  description = "GCP project ID"
  type        = string
}

variable "billing_account" {
  description = "Billing account ID for the cost alert"
  type        = string
}

variable "budget_amount" {
  description = "Monthly alert threshold, in the billing account's currency"
  type        = number
  default     = 500
}

variable "region" {
  description = "Must be an Always Free e2-micro region"
  type        = string
  default     = "us-central1"

  validation {
    condition     = contains(["us-central1", "us-west1", "us-east1"], var.region)
    error_message = "e2-micro is only free in us-central1, us-west1 and us-east1."
  }
}

variable "zone" {
  description = "Zone inside the chosen region"
  type        = string
  default     = "us-central1-a"
}

variable "domain" {
  description = "FQDN that will serve DoH, e.g. dns.example.com"
  type        = string
}

variable "acme_email" {
  description = "Email for Let's Encrypt expiry notices"
  type        = string
}
