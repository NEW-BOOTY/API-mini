#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Governance API service launcher.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec python3 "$SCRIPT_DIR/services/governance_api/app/server.py"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
