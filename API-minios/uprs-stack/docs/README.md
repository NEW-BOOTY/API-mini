# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
# License: Proprietary. No redistribution without explicit permission.
# ---
# UPRS Compliance API Stack

**Created:** 2025-12-19T06:31:36Z  
**Description:** Unified Policy Risk Scoring (UPRS) with cryptographic provenance, machine-readable policies, composite risk scoring, enforceable decisions, and signed attestations.

## Quick start

- Ensure Podman and Buildah are installed and running.
- Run `podman-compose` from `infra` directory:

```
cd infra
podman-compose up -d --build
```

## Smoke test

```
curl -sS -X POST http://localhost:8080/risk/score-and-enforce \
  -H 'Content-Type: application/json' \
  -d '{
    "asset": {
      "id": "asset-smoke",
      "type": "dataset",
      "contains_pii": true,
      "content_ratio": { "third_party": 0.2 },
      "copyright": { "owner": "Royal" },
      "safety": { "flags": [] }
    },
    "context": {
      "region": "US",
      "approvals": 1,
      "runtime": { "secure_mode": true, "uptime_hours": 48 }
    }
  }' | jq .
```

Expected output fields: `risk`, `components`, `decision`, `actions`, `attestation.signature`.

## Database inspection

```
# Exec into Postgres
podman exec -it $(podman ps --format '{{.Names}}' | grep postgres) psql -U uprs_user -d uprs_db -c "SELECT id, created, asset_id, decision, score FROM attestations ORDER BY id DESC LIMIT 5;"
```

## Teardown

```
cd infra
podman-compose down
podman volume rm uprs-pgdata
```
