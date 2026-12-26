"""
Satellite telemetry ingestion.

Default (zero-cost): write JSON to GCS (or stdout if GCS_BUCKET is unset).
Qdrant / LangGraph remain optional extras when those libraries and hosts exist.
"""

from __future__ import annotations

import json
import logging
import os
from datetime import datetime, timezone
from typing import Any, Dict, List

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

try:
    from qdrant_client import QdrantClient
    from qdrant_client.models import Distance, PointStruct, VectorParams
except ImportError:
    QdrantClient = None
    Distance = None
    PointStruct = None
    VectorParams = None

try:
    from langgraph.graph import END, StateGraph
    from typing_extensions import TypedDict
except ImportError:
    StateGraph = None
    END = None
    TypedDict = None

if StateGraph:
    class TelemetryState(TypedDict):
        telemetry_id: str
        vector_data: List[float]
        anomaly_score: float
        is_critical: bool
        action_taken: str
else:
    TelemetryState = None


def build_audit_object(telemetry_id: str, vector_data: List[float], metadata: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "telemetry_id": telemetry_id,
        "vector_dim": len(vector_data),
        "metadata": metadata,
        "ingested_at": datetime.now(timezone.utc).isoformat(),
    }


def write_gcs_json(bucket_name: str, object_name: str, payload: Dict[str, Any]) -> None:
    from google.cloud import storage

    client = storage.Client()
    blob = client.bucket(bucket_name).blob(object_name)
    blob.upload_from_string(json.dumps(payload), content_type="application/json")


class TelemetryProcessor:
    def __init__(
        self,
        qdrant_host: str | None = None,
        qdrant_port: int = 6333,
        gcs_bucket: str | None = None,
    ):
        self.qdrant_client = None
        self.collection_name = "satellite_telemetry"
        self.gcs_bucket = gcs_bucket if gcs_bucket is not None else os.environ.get("GCS_BUCKET", "")

        host = qdrant_host if qdrant_host is not None else os.environ.get("QDRANT_HOST", "")
        if host and QdrantClient:
            try:
                self.qdrant_client = QdrantClient(host=host, port=qdrant_port)
                if not self.qdrant_client.collection_exists(self.collection_name):
                    self.qdrant_client.create_collection(
                        collection_name=self.collection_name,
                        vectors_config=VectorParams(size=128, distance=Distance.COSINE),
                    )
                logger.info("Connected to Qdrant (optional extra).")
            except Exception as exc:  # noqa: BLE001 — optional extra must not break ingest
                logger.warning("Qdrant disabled: %s", exc)
                self.qdrant_client = None

        self.workflow = self._build_langgraph_workflow()

    def _build_langgraph_workflow(self) -> Any:
        if not StateGraph:
            return None

        def evaluate_anomaly(state: TelemetryState) -> TelemetryState:
            score = sum(state["vector_data"]) / len(state["vector_data"])
            state["anomaly_score"] = score
            state["is_critical"] = score > 0.8
            return state

        def trigger_alert(state: TelemetryState) -> TelemetryState:
            logger.error("CRITICAL ANOMALY DETECTED for ID %s", state["telemetry_id"])
            state["action_taken"] = "alerted_operator"
            return state

        def check_critical(state: TelemetryState) -> str:
            return "trigger_alert" if state["is_critical"] else "end"

        workflow = StateGraph(TelemetryState)
        workflow.add_node("evaluate", evaluate_anomaly)
        workflow.add_node("trigger_alert", trigger_alert)
        workflow.set_entry_point("evaluate")
        workflow.add_conditional_edges("evaluate", check_critical, {
            "trigger_alert": "trigger_alert",
            "end": END,
        })
        workflow.add_edge("trigger_alert", END)
        return workflow.compile()

    def process_incoming(self, telemetry_id: str, vector_data: List[float], metadata: Dict[str, Any]) -> Dict[str, Any]:
        logger.info("Processing telemetry %s", telemetry_id)
        payload = build_audit_object(telemetry_id, vector_data, metadata)
        object_name = f"raw/telemetry/{telemetry_id}.json"

        if self.gcs_bucket:
            write_gcs_json(self.gcs_bucket, object_name, payload)
            logger.info("Wrote gs://%s/%s", self.gcs_bucket, object_name)
        else:
            logger.info("GCS_BUCKET unset; audit payload %s", json.dumps(payload))

        if self.qdrant_client and PointStruct:
            point = PointStruct(
                id=hash(telemetry_id) % (10**8),
                vector=vector_data,
                payload=metadata,
            )
            self.qdrant_client.upsert(collection_name=self.collection_name, points=[point])

        if self.workflow:
            initial_state = TelemetryState(
                telemetry_id=telemetry_id,
                vector_data=vector_data,
                anomaly_score=0.0,
                is_critical=False,
                action_taken="none",
            )
            self.workflow.invoke(initial_state)

        return payload


if __name__ == "__main__":
    processor = TelemetryProcessor()
    processor.process_incoming(
        telemetry_id="sat-A-1001",
        vector_data=[0.1] * 128,
        metadata={"timestamp": "2026-06-03T10:00:00Z", "sensor": "thermal"},
    )
    processor.process_incoming(
        telemetry_id="sat-A-1002",
        vector_data=[0.95] * 128,
        metadata={"timestamp": "2026-06-03T10:05:00Z", "sensor": "thermal"},
    )
