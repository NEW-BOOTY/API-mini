#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Zero-trust API gateway launcher.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec python3 "$SCRIPT_DIR/services/api_gateway/gateway.py"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
