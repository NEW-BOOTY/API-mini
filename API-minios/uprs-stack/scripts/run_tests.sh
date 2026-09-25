#!/usr/bin/env bash
# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
# License: Proprietary. No redistribution without explicit permission.
# ---
set -Eeuo pipefail
API_URL="${API_URL:-http://localhost:8080}"

remediate() {
  echo "Attempting remediation: restarting API service"
  (cd infra && podman-compose restart api) || true
  sleep 3
}

echo "Running readiness"
curl -fsS "${API_URL}/readiness" || { remediate; curl -fsS "${API_URL}/readiness" || exit 1; }

echo "Running smoke test"
resp="$(curl -sS -X POST "${API_URL}/risk/score-and-enforce" -H 'Content-Type: application/json' -d '{
  "asset": {
    "id": "asset-test",
    "type": "dataset",
    "contains_pii": true,
    "content_ratio": { "third_party": 0.3 },
    "copyright": { "owner": "Royal" },
    "safety": { "flags": [] }
  },
  "context": {
    "region": "US",
    "approvals": 1,
    "runtime": { "secure_mode": true, "uptime_hours": 72 }
  }
}')"

echo "$resp" | jq -e '.risk and .components and .decision and .attestation.signature' >/dev/null || { echo "Smoke test failed"; remediate; exit 1; }
echo "Smoke test passed"
