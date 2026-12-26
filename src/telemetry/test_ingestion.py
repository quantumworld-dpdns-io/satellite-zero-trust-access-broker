from ingestion import build_audit_object


def test_build_audit_object() -> None:
    payload = build_audit_object("sat-1", [0.1, 0.2], {"sensor": "thermal"})
    assert payload["telemetry_id"] == "sat-1"
    assert payload["vector_dim"] == 2
    assert payload["metadata"]["sensor"] == "thermal"
    assert "ingested_at" in payload
