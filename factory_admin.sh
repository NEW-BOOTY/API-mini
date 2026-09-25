#!/usr/bin/env bash
# =============================================================================
# API FACTORY - ADMIN CONTROL SURFACE
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMAND="${1:-status}"
shift || true

case "$COMMAND" in
  status)
    python3 "$SCRIPT_DIR/tools/factory_platform.py" admin status "$@"
    ;;
  meter)
    python3 "$SCRIPT_DIR/tools/factory_platform.py" event --kind metering "$@"
    ;;
  bill)
    python3 "$SCRIPT_DIR/tools/factory_platform.py" event --kind billing "$@"
    ;;
  compliance-export)
    python3 "$SCRIPT_DIR/tools/factory_platform.py" compliance export "$@"
    ;;
  *)
    echo "Usage: $0 {status|meter|bill|compliance-export}" >&2
    exit 2
    ;;
esac

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
