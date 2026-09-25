#!/usr/bin/env bash
# =============================================================================
# API FACTORY - ARTIFACT ATTESTATION
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
python3 "$SCRIPT_DIR/tools/factory_platform.py" attest "$@"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
