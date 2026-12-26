# Satellite Zero Trust Access Broker — architecture

Zero-trust JIT decision API for satellite command / telemetry. **Default cloud = GCP Always Free.**

| Layer | Service | Usage |
|-------|---------|--------|
| Compute | Cloud Run (`min_instances=0`) | REST decision API |
| Compute | Cloud Functions (GCS trigger) | Audit upload → Firestore / BigQuery |
| Data | Firestore | session / JIT tokens (TTL) / user / event |
| Object | GCS | raw audit logs (lifecycle delete) |
| Analytics | BigQuery (~1 TB query/month) | security event SQL demo |
| Observe | Logging / Monitoring | free-tier logs + metrics |
| Cost | Billing Budget **$0.0** | email on any spend; `enable_e2_micro` stays false |

Not in default: GKE, Cloud SQL, Memorystore, always-on e2-micro, Qdrant.

Local / CI uses an in-memory JIT store. Cloud Run sets `FIRESTORE_PROJECT` to use Firestore.

Frontend stays off-cloud. PQC enclave and Wasmtime sandbox stay local.
