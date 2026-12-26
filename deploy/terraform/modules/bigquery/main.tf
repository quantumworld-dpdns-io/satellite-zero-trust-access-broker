variable "dataset_id" {
  type = string
}

variable "location" {
  type = string
}

variable "labels" {
  type = map(string)
}

resource "google_bigquery_dataset" "audit" {
  dataset_id                 = var.dataset_id
  location                   = var.location
  labels                     = var.labels
  delete_contents_on_destroy = true

  # Keep demo tables inside Always Free storage (~10 GB).
  default_table_expiration_ms = 1000 * 60 * 60 * 24 * 14
}

resource "google_bigquery_table" "events" {
  dataset_id          = google_bigquery_dataset.audit.dataset_id
  table_id            = "events"
  deletion_protection = false
  labels              = var.labels

  time_partitioning {
    type  = "DAY"
    field = "received_at"
  }

  schema = jsonencode([
    { name = "event_id", type = "STRING", mode = "REQUIRED" },
    { name = "object_name", type = "STRING", mode = "NULLABLE" },
    { name = "received_at", type = "TIMESTAMP", mode = "REQUIRED" },
    { name = "payload", type = "JSON", mode = "NULLABLE" },
  ])
}

output "dataset_id" {
  value = google_bigquery_dataset.audit.dataset_id
}

output "table_id" {
  value = google_bigquery_table.events.table_id
}
