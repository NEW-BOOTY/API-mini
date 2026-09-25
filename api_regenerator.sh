#!/usr/bin/env bash
# =============================================================================
# API FACTORY - REGENERATOR
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================

set -euo pipefail

ROYALTY_COPYRIGHT_TEXT="Copyright © Devin B. Royal. All Rights Reserved."
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="${BASE_DIR:-$SCRIPT_DIR/.factory_state}"
LOGS_DIR="$BASE_DIR/logs"
CONTROLS_DIR="$BASE_DIR/controls"
REGEN_ENABLED_FILE="$CONTROLS_DIR/regenerator.enabled"
LOG_FILE="$LOGS_DIR/api_regenerator.log"

mkdir -p "$LOGS_DIR" "$CONTROLS_DIR"

log() {
  printf '[%s] [REGEN] %s\n' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" "$*" | tee -a "$LOG_FILE"
}

main() {
  local interval="${1:-300}"
  local designer="$SCRIPT_DIR/API_DESIGNER.SH"

  if [[ ! -x "$designer" && ! -f "$designer" ]]; then
    log "Designer script is missing: $designer"
    exit 1
  fi

  if [[ ! "$interval" =~ ^[0-9]+$ ]] || (( interval < 5 )); then
    log "Interval must be an integer >= 5 seconds."
    exit 1
  fi

  log "Regenerator starting. Interval=${interval}s"
  while true; do
    if [[ "${REGENERATOR_ENABLED:-0}" == "1" || -f "$REGEN_ENABLED_FILE" ]]; then
      log "Regeneration enabled; triggering designer."
      GENERATE_COUNT="${GENERATE_COUNT:-1}" bash "$designer" || log "Designer failed; continuing."
    else
      log "Regeneration idle; create $REGEN_ENABLED_FILE or set REGENERATOR_ENABLED=1 to enable scheduled generation."
    fi
    sleep "$interval"
  done
}

main "$@"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
