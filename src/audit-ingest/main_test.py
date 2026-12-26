from main import build_event_doc, event_id_from_object, parse_audit_bytes


def test_event_id_from_object() -> None:
    assert event_id_from_object("raw/a.json") == "raw_a.json"


def test_parse_and_build() -> None:
    payload = parse_audit_bytes(b'{"action":"allow","user":"operator-alpha"}')
    doc = build_event_doc("raw/a.json", payload, "2026-09-07T00:00:00+00:00")
    assert doc["payload"]["action"] == "allow"
    assert doc["event_id"] == "raw_a.json"
