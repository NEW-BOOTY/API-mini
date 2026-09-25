#!/usr/bin/env bash
# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
# License: Proprietary. No redistribution without explicit permission.
# ---
set -Eeuo pipefail
API_URL="${API_URL:-http://localhost:8080}"
curl -fsS "${API_URL}/healthz" && echo "API healthy" || { echo "API unhealthy"; exit 1; }
