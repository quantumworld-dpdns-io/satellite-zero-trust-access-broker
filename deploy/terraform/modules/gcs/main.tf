terraform {
  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

variable "name_prefix" {
  type = string
}

variable "location" {
  type = string
}

variable "expiration_days" {
  type = number
}

variable "labels" {
  type = map(string)
}

resource "random_id" "suffix" {
  byte_length = 2
}

resource "google_storage_bucket" "audit" {
  name                        = "${var.name_prefix}-audit-${random_id.suffix.hex}"
  location                    = var.location
  uniform_bucket_level_access = true
  force_destroy               = true
  labels                      = var.labels
  public_access_prevention    = "enforced"

  lifecycle_rule {
    condition {
      age = var.expiration_days
    }
    action {
      type = "Delete"
    }
  }
}

resource "google_storage_bucket" "source" {
  name                        = "${var.name_prefix}-fn-src-${random_id.suffix.hex}"
  location                    = var.location
  uniform_bucket_level_access = true
  force_destroy               = true
  labels                      = var.labels
  public_access_prevention    = "enforced"

  lifecycle_rule {
    condition {
      age = 7
    }
    action {
      type = "Delete"
    }
  }
}

output "audit_bucket" {
  value = google_storage_bucket.audit.name
}

output "source_bucket" {
  value = google_storage_bucket.source.name
}
