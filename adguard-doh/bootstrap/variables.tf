variable "billing_account" {
  description = "Billing account ID, e.g. 0X0X0X-0X0X0X-0X0X0X (gcloud billing accounts list)"
  type        = string
}

variable "project_name" {
  description = "Prefix for the new project ID; a random suffix is added"
  type        = string
  default     = "adguard-doh"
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
