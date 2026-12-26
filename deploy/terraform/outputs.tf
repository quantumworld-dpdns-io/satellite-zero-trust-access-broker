output "cloud_run_uri" {
  value = module.cloudrun.uri
}

output "audit_bucket" {
  value = module.gcs.audit_bucket
}

output "firestore_database" {
  value = module.firestore.database_name
}

output "bigquery_dataset" {
  value = module.bigquery.dataset_id
}

output "bigquery_table" {
  value = module.bigquery.table_id
}

output "function_name" {
  value = module.functions.function_name
}

output "gateway_secret" {
  value     = var.gateway_shared_secret != "" ? var.gateway_shared_secret : random_password.gateway_secret.result
  sensitive = true
}

output "budget_name" {
  value = module.budget.display_name
}
