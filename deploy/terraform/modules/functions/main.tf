variable "name_prefix" {
  type = string
}

variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "source_bucket" {
  type = string
}

variable "source_object" {
  type = string
}

variable "audit_bucket" {
  type = string
}

variable "firestore_db" {
  type = string
}

variable "bq_dataset" {
  type = string
}

variable "bq_table" {
  type = string
}

variable "labels" {
  type = map(string)
}

resource "google_service_account" "fn" {
  account_id   = "${substr(var.name_prefix, 0, 20)}-fn"
  display_name = "sztab audit function"
}

resource "google_project_iam_member" "fn_firestore" {
  project = var.project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${google_service_account.fn.email}"
}

resource "google_project_iam_member" "fn_bq" {
  project = var.project_id
  role    = "roles/bigquery.dataEditor"
  member  = "serviceAccount:${google_service_account.fn.email}"
}

resource "google_storage_bucket_iam_member" "fn_reader" {
  bucket = var.audit_bucket
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.fn.email}"
}

data "google_storage_project_service_account" "gcs" {
  project = var.project_id
}

resource "google_project_iam_member" "gcs_pubsub" {
  project = var.project_id
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${data.google_storage_project_service_account.gcs.email_address}"
}

resource "google_project_iam_member" "fn_eventarc" {
  project = var.project_id
  role    = "roles/eventarc.eventReceiver"
  member  = "serviceAccount:${google_service_account.fn.email}"
}

resource "google_cloudfunctions2_function" "audit" {
  name     = "${var.name_prefix}-audit"
  location = var.region
  labels   = var.labels

  build_config {
    runtime     = "python312"
    entry_point = "on_gcs_finalize"
    source {
      storage_source {
        bucket = var.source_bucket
        object = var.source_object
      }
    }
  }

  service_config {
    max_instance_count    = 1
    min_instance_count    = 0
    available_memory      = "256M"
    timeout_seconds       = 60
    service_account_email = google_service_account.fn.email
    ingress_settings      = "ALLOW_INTERNAL_ONLY"
    environment_variables = {
      FIRESTORE_PROJECT  = var.project_id
      FIRESTORE_DATABASE = var.firestore_db
      BQ_DATASET         = var.bq_dataset
      BQ_TABLE           = var.bq_table
    }
  }

  event_trigger {
    trigger_region        = var.region
    event_type            = "google.cloud.storage.object.v1.finalized"
    retry_policy          = "RETRY_POLICY_DO_NOT_RETRY"
    service_account_email = google_service_account.fn.email
    event_filters {
      attribute = "bucket"
      value     = var.audit_bucket
    }
  }

  depends_on = [
    google_project_iam_member.gcs_pubsub,
    google_project_iam_member.fn_eventarc,
  ]
}

output "function_name" {
  value = google_cloudfunctions2_function.audit.name
}
