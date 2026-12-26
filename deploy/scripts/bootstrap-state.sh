#!/usr/bin/env bash
# Optional GCS terraform state. Default apply uses local state.
set -euo pipefail

PROJECT="${GOOGLE_CLOUD_PROJECT:?set GOOGLE_CLOUD_PROJECT}"
REGION="${GOOGLE_CLOUD_REGION:-us-central1}"
BUCKET="${PROJECT}-sztab-tfstate"

gcloud storage buckets describe "gs://${BUCKET}" >/dev/null 2>&1 || \
  gcloud storage buckets create "gs://${BUCKET}" --project="$PROJECT" --location="$REGION" --uniform-bucket-level-access

echo "backend bucket=gs://${BUCKET}"
echo "Copy deploy/terraform/backend.hcl.example → backend.hcl and terraform init -backend-config=backend.hcl"
