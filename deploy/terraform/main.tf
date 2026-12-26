terraform {
  required_version = ">= 1.9"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.6"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  name_prefix = "sztab-${var.environment}"
  labels = {
    environment = var.environment
    project     = "satellite-zero-trust-access-broker"
    managed-by  = "terraform"
    cost-guard  = "zero-cost-default"
  }
}

resource "google_project_service" "apis" {
  for_each = toset([
    "run.googleapis.com",
    "cloudfunctions.googleapis.com",
    "cloudbuild.googleapis.com",
    "eventarc.googleapis.com",
    "firestore.googleapis.com",
    "storage.googleapis.com",
    "bigquery.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "iam.googleapis.com",
    "pubsub.googleapis.com",
    "artifactregistry.googleapis.com",
    "billingbudgets.googleapis.com",
  ])
  project            = var.project_id
  service            = each.key
  disable_on_destroy = false
}

data "archive_file" "audit_fn" {
  type        = "zip"
  source_dir  = "${path.module}/../../src/audit-ingest"
  output_path = "${path.module}/.build/audit-ingest.zip"
  excludes    = ["*_test.py", "__pycache__", "*.pyc"]
}

module "budget" {
  source = "./modules/budget"

  billing_account = var.billing_account
  display_name    = "${local.name_prefix}-zero-cost"
  alert_email     = var.alert_email
  project_id      = var.project_id
}

module "firestore" {
  source = "./modules/firestore"

  project_id = var.project_id
  location   = var.region
  depends_on = [google_project_service.apis]
}

module "gcs" {
  source = "./modules/gcs"

  name_prefix     = local.name_prefix
  location        = var.region
  expiration_days = var.log_expiration_days
  labels          = local.labels
  depends_on      = [google_project_service.apis]
}

module "bigquery" {
  source = "./modules/bigquery"

  dataset_id = replace("${local.name_prefix}_audit", "-", "_")
  location   = var.region
  labels     = local.labels
  depends_on = [google_project_service.apis]
}

module "functions" {
  source = "./modules/functions"

  name_prefix   = local.name_prefix
  project_id    = var.project_id
  region        = var.region
  source_bucket = module.gcs.source_bucket
  source_object = google_storage_bucket_object.fn_source.name
  audit_bucket  = module.gcs.audit_bucket
  firestore_db  = module.firestore.database_name
  bq_dataset    = module.bigquery.dataset_id
  bq_table      = module.bigquery.table_id
  labels        = local.labels
  depends_on    = [google_project_service.apis]
}

resource "google_storage_bucket_object" "fn_source" {
  name   = "functions/audit-ingest-${data.archive_file.audit_fn.output_md5}.zip"
  bucket = module.gcs.source_bucket
  source = data.archive_file.audit_fn.output_path
}

module "cloudrun" {
  source = "./modules/cloudrun"

  name_prefix       = local.name_prefix
  project_id        = var.project_id
  region            = var.region
  image             = var.gateway_image
  firestore_project = var.project_id
  audit_bucket      = module.gcs.audit_bucket
  ingest_secret     = var.gateway_shared_secret != "" ? var.gateway_shared_secret : random_password.gateway_secret.result
  labels            = local.labels
  depends_on        = [google_project_service.apis]
}

resource "random_password" "gateway_secret" {
  length  = 32
  special = false
}

resource "google_storage_bucket_iam_member" "gateway_writer" {
  bucket = module.gcs.audit_bucket
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${module.cloudrun.service_account_email}"
}

resource "google_project_iam_member" "gateway_firestore" {
  project = var.project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${module.cloudrun.service_account_email}"
}
