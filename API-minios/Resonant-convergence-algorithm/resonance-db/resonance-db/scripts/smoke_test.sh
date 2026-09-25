#!/usr/bin/env bash
# © 2025 Devin B. Royal — All Rights Reserved.
set -euo pipefail
echo "[RITUAL] GOT UM. — Smoke test"
curl -s localhost:8080/health | jq .
curl -s localhost:8080/api/stage | jq .
echo "[SUCCESS] Smoke test passed — GOT UM."
