#!/usr/bin/env bash
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# One-command launcher for the JAVA1KIND Operator Control Panel.
# Sources the project .env (so GOVERNANCE_API_KEY is available) and starts the
# stdlib http.server panel on 127.0.0.1:8099.
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Load project .env (panel also loads it itself, but source here so the launch
# shell and any subprocess inherit the same environment).
ENV_FILE="$ROOT_DIR/.env"
if [[ -f "$ENV_FILE" ]]; then
  set -a; # shellcheck disable=SC1090
  source "$ENV_FILE"; set +a
fi

if [[ -z "${GOVERNANCE_API_KEY:-}" ]]; then
  echo "FATAL: GOVERNANCE_API_KEY not set. Set it in $ENV_FILE first." >&2
  exit 1
fi

export PANEL_HOST="${PANEL_HOST:-127.0.0.1}"
export PANEL_PORT="${PANEL_PORT:-8099}"

echo "Starting JAVA1KIND Operator Control Panel on http://${PANEL_HOST}:${PANEL_PORT}"
echo "  demo gateway :8787 · governance :8090 · threatshield :8900"
echo "  default login: the value of GOVERNANCE_API_KEY"
exec python3 "$SCRIPT_DIR/panel.py"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
