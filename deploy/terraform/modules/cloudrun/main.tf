variable "name_prefix" {
  type = string
}

variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "image" {
  type = string
}

variable "firestore_project" {
  type = string
}

variable "audit_bucket" {
  type = string
}

variable "ingest_secret" {
  type      = string
  sensitive = true
}

variable "labels" {
  type = map(string)
}

resource "google_service_account" "run" {
  account_id   = "${substr(var.name_prefix, 0, 19)}-run"
  display_name = "sztab cloud run gateway"
}

resource "google_cloud_run_v2_service" "gateway" {
  name     = "${var.name_prefix}-gateway"
  location = var.region
  ingress  = "INGRESS_TRAFFIC_ALL"
  labels   = var.labels

  template {
    service_account = google_service_account.run.email
    scaling {
      min_instance_count = 0
      max_instance_count = 1
    }
    containers {
      image = var.image
      resources {
        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
      }
      env {
        name  = "FIRESTORE_PROJECT"
        value = var.firestore_project
      }
      env {
        name  = "GCS_AUDIT_BUCKET"
        value = var.audit_bucket
      }
      env {
        name  = "GATEWAY_SECRET"
        value = var.ingest_secret
      }
      ports {
        container_port = 8080
      }
    }
  }

  lifecycle {
    ignore_changes = [
      template[0].containers[0].image,
    ]
  }
}

resource "google_cloud_run_v2_service_iam_member" "public_invoker" {
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.gateway.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

output "uri" {
  value = google_cloud_run_v2_service.gateway.uri
}

output "service_account_email" {
  value = google_service_account.run.email
}

output "service_name" {
  value = google_cloud_run_v2_service.gateway.name
}
