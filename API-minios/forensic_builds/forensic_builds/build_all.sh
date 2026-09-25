#!/usr/bin/env bash
#
# build_all.sh – Enterprise build orchestrator for forensic platforms
# Runs each build_<platform>.sh script with robust error handling.
#
# Usage:
#   ./build_all.sh [--dry-run] [--verbose] [--debug]
#

set -Eeuo pipefail
IFS=$'\n\t'

#=== GLOBAL CONFIG =====================================================
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="$ROOT_DIR/logs"
DIST_DIR="$ROOT_DIR/dist"
LIB_DIR="$ROOT_DIR/lib"
SCRIPTS_DIR="$ROOT_DIR/scripts"
mkdir -p "$LOG_DIR" "$DIST_DIR"

source "$LIB_DIR/logging.sh"
source "$LIB_DIR/error_handling.sh"
source "$LIB_DIR/utils.sh"

log_info "Initializing enterprise forensic platform builds…"

#=== PARSE FLAGS =======================================================
DRY_RUN=false; VERBOSE=false; DEBUG=false
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --verbose) VERBOSE=true ;;
    --debug) set -x; DEBUG=true ;;
    *) log_warn "Unknown option: $arg" ;;
  esac
done

#=== BUILD EXECUTION ====================================================
build_platform() {
  local platform="$1"
  local script="$SCRIPTS_DIR/build_${platform}.sh"
  local logfile="$LOG_DIR/${platform}.log"

  if [[ ! -x "$script" ]]; then
    log_error "Missing build script: $script"
    return 1
  fi

  log_info "Starting build for ${platform}…"
  if $DRY_RUN; then
    log_info "[DRY RUN] Would execute: $script"
    return 0
  fi

  {
    echo "=== $(date '+%F %T') | BUILD START: $platform ==="
    "$script"
    echo "=== $(date '+%F %T') | BUILD COMPLETE: $platform ==="
  } >>"$logfile" 2>&1 || {
    log_error "Build failed for ${platform} (see ${logfile})"
    return 1
  }

  log_success "Build completed successfully for ${platform}"
}

#=== MAIN LOOP =========================================================
PLATFORMS=(
  "crossstitch" "vaultchain" "cloudforensica" "mobile_orchestrator"
  "memprobe" "forensim" "quantumproof" "forenci" "endpointguard"
  "privtrack" "rpm" "chainwitness" "forenops" "intelmesh"
)

for p in "${PLATFORMS[@]}"; do
  build_platform "$p"
done

log_success "All platform builds finished."
