variable "project_id" {
  description = "GCP project ID"
  type        = string
}

variable "region" {
  description = "Always Free-friendly region (us-central1 / us-west1 / us-east1)"
  type        = string
  default     = "us-central1"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "billing_account" {
  description = "Billing account ID for the $0.0 budget (XXXXXX-XXXXXX-XXXXXX)"
  type        = string
}

variable "alert_email" {
  description = "Email for GCP budget alerts"
  type        = string
}

variable "gateway_image" {
  description = "Cloud Run image. Bootstrap uses the public Cloud Run hello image; Ansible replaces it from source."
  type        = string
  default     = "us-docker.pkg.dev/cloudrun/container/hello"
}

variable "gateway_shared_secret" {
  description = "Optional X-Gateway-Token for mutating routes. Empty generates one."
  type        = string
  default     = ""
  sensitive   = true
}

variable "log_expiration_days" {
  type    = number
  default = 14
}

variable "enable_e2_micro" {
  description = "Always-on e2-micro is not in the zero-cost default. Must stay false."
  type        = bool
  default     = false

  validation {
    condition     = var.enable_e2_micro == false
    error_message = "e2-micro is excluded from the zero-cost default. Keep enable_e2_micro=false."
  }
}
