#!/usr/bin/env bash
# =============================================================================
# API FACTORY - GOVERNED SCANNER
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="code-only"

case "${1:-}" in
  --code-only) MODE="code-only"; shift ;;
  --products-only) MODE="products-only"; shift ;;
  --full-but-quiet) MODE="full-but-quiet"; shift ;;
  --diagnostics) MODE="diagnostics"; shift ;;
  "") ;;
  *) echo "Usage: $0 [--code-only|--products-only|--full-but-quiet|--diagnostics]" >&2; exit 2 ;;
esac

python3 "$SCRIPT_DIR/tools/factory_platform.py" scan --mode "$MODE" "$@"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
