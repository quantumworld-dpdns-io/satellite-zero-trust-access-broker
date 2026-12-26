#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${1:-$ROOT/deploy/terraform/.build/audit-ingest.zip}"
mkdir -p "$(dirname "$OUT")"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cp "$ROOT/src/audit-ingest/main.py" "$TMP/"
cp "$ROOT/src/audit-ingest/requirements.txt" "$TMP/"
(cd "$TMP" && zip -qr "$OUT" .)
echo "wrote $OUT"
