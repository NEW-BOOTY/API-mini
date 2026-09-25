#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Production health checker for SPOS.
# =============================================================================

set -euo pipefail

BASE_URL="${SPOS_HEALTH_URL:-http://127.0.0.1:8787}"
EXPECTED="${SPOS_HEALTH_EXPECTED:-api_gateway}"

response="$(curl -fsS "$BASE_URL/health")"
printf '%s\n' "$response"
printf '%s' "$response" | grep -q "$EXPECTED"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
