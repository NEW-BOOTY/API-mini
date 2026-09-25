#!/usr/bin/env bash
# =============================================================================
# API FACTORY - POLYGLOT REGISTRY CHECK
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ "${1:-}" == "--bootstrap" ]]; then
  python3 "$SCRIPT_DIR/tools/factory_platform.py" registry check --bootstrap
else
  python3 "$SCRIPT_DIR/tools/factory_platform.py" registry check "$@"
fi

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
