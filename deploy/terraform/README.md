# Zero-cost default (GCP)

Cloud Run (`min_instances=0`), Cloud Functions on GCS finalize, Firestore (JIT TTL),
BigQuery demo table, and a **$0.0** billing budget (notify on any spend).

Always-on e2-micro is **validation-blocked**. Apply is local only.

```bash
make cost-guard
make infra-plan
make infra-apply
make infra-verify
make infra-destroy
```

Set `project_id`, `billing_account`, and `alert_email` in `envs/dev/terraform.tfvars` before apply.

After the first apply, deploy the real gateway image from source (Cloud Build 120 min/day free):

```bash
gcloud run deploy sztab-dev-gateway --source src/gateway --region us-central1 --min-instances=0 --max-instances=1 --memory=512Mi
```

Qdrant / Memorystore / GKE are not in this stack.
