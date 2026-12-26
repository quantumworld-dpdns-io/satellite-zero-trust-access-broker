variable "project_id" {
  type = string
}

variable "location" {
  type = string
}

resource "google_firestore_database" "default" {
  project     = var.project_id
  name        = "(default)"
  location_id = var.location
  type        = "FIRESTORE_NATIVE"

  delete_protection_state = "DELETE_PROTECTION_DISABLED"
}

resource "google_firestore_field" "jit_ttl" {
  project    = var.project_id
  database   = google_firestore_database.default.name
  collection = "jit_tokens"
  field      = "expires_at"

  ttl_config {}
}

output "database_name" {
  value = google_firestore_database.default.name
}
