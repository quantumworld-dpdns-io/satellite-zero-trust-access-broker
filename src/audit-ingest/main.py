"""GCS finalize trigger: audit JSON → Firestore events + optional BigQuery."""

from __future__ import annotations

import json
import os
from datetime import datetime, timezone
from typing import Any

FIRESTORE_PROJECT = os.environ.get("FIRESTORE_PROJECT", "")
FIRESTORE_DATABASE = os.environ.get("FIRESTORE_DATABASE", "(default)")
BQ_DATASET = os.environ.get("BQ_DATASET", "")
BQ_TABLE = os.environ.get("BQ_TABLE", "events")


def event_id_from_object(object_name: str) -> str:
    return object_name.replace("/", "_")


def build_event_doc(object_name: str, payload: dict[str, Any], received_at: str) -> dict[str, Any]:
    return {
        "event_id": event_id_from_object(object_name),
        "object_name": object_name,
        "received_at": received_at,
        "payload": payload,
    }


def parse_audit_bytes(raw: bytes) -> dict[str, Any]:
    data = json.loads(raw.decode("utf-8"))
    if not isinstance(data, dict):
        raise ValueError("audit object must be a JSON object")
    return data


def on_gcs_finalize(cloud_event: Any) -> None:
    from google.cloud import bigquery, firestore, storage

    data = cloud_event.data or {}
    bucket_name = data.get("bucket")
    object_name = data.get("name")
    if not bucket_name or not object_name:
        return
    if object_name.startswith("functions/"):
        return

    client = storage.Client(project=FIRESTORE_PROJECT or None)
    raw = client.bucket(bucket_name).blob(object_name).download_as_bytes()
    payload = parse_audit_bytes(raw)
    received_at = datetime.now(timezone.utc).isoformat()
    doc = build_event_doc(object_name, payload, received_at)

    db = firestore.Client(project=FIRESTORE_PROJECT or None, database=FIRESTORE_DATABASE)
    db.collection("events").document(doc["event_id"]).set(doc)

    if BQ_DATASET:
        bq = bigquery.Client(project=FIRESTORE_PROJECT or None)
        table = f"{bq.project}.{BQ_DATASET}.{BQ_TABLE}"
        bq.insert_rows_json(table, [{
            "event_id": doc["event_id"],
            "object_name": object_name,
            "received_at": received_at,
            "payload": json.dumps(payload),
        }])
