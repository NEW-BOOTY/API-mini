/*
Copyright © 2025 Devin B. Royal.
All Rights Reserved.
*/
#!/usr/bin/env bash
#
# build_all.sh - Enterprise build orchestrator for 14 forensic/security platforms
#
# This script bootstraps helper libraries and platform build stubs (scripts/),
# then orchestrates executing each build_<platform>.sh with robust error handling,
# logging, retries, checksum generation, and packaging.
#
# Usage:
#   ./build_all.sh [--dry-run] [--verbose] [--debug] [--parallel N] [--rotate-logs N]
#
# Examples:
#   ./build_all.sh --verbose
#   ./build_all.sh --dry-run
#
# Notes:
# - This orchestrator is safe-to-run on macOS and Linux. It will NOT perform
#   destructive operations by default. Platform build scripts are skeletons
#   you should extend to implement real build logic (Java/Maven, Python, Docker).
# - Secrets must be provided via environment variables or a secure secret store.
# - The script will create directories: lib/ scripts/ logs/ dist/
#
set -Eeuo pipefail
IFS=$'\n\t'

# ---------------------------
# Configuration (tune as needed)
# ---------------------------
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB_DIR="${ROOT_DIR}/lib"
SCRIPTS_DIR="${ROOT_DIR}/scripts"
LOG_DIR="${ROOT_DIR}/logs"
DIST_DIR="${ROOT_DIR}/dist"
ENV_FILE="${ROOT_DIR}/.env"
PLATFORMS=(
  "crossstitch" "vaultchain" "cloudforensica" "mobile_orchestrator"
  "memprobe" "forensim" "quantumproof" "forenci" "endpointguard"
  "privtrack" "rpm" "chainwitness" "forenops" "intelmesh"
)
RETRIES=2
SLEEP_BETWEEN_RETRIES=3
PARALLEL_JOBS=1
LOG_ROTATE_KEEP=5
DRY_RUN=false
VERBOSE=false
DEBUG=false

TIMESTAMP="$(date -u +'%Y%m%dT%H%M%SZ')"
MASTER_LOG="${LOG_DIR}/build_all.${TIMESTAMP}.log"

# ---------------------------
# Utility: safe echo with timestamp
# ---------------------------
log_ts() { date -u '+%Y-%m-%dT%H:%M:%SZ'; }
log() { printf "%s [INFO] %s\n" "$(log_ts)" "$*"; }
log_warn() { printf "%s [WARN] %s\n" "$(log_ts)" "$*" >&2; }
log_error() { printf "%s [ERROR] %s\n" "$(log_ts)" "$*" >&2; }
log_debug() { if $VERBOSE || $DEBUG; then printf "%s [DEBUG] %s\n" "$(log_ts)" "$*"; fi }

# ---------------------------
# Pre-flight: parse args
# ---------------------------
while [[ ${#} -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=true; shift ;;
    --verbose) VERBOSE=true; shift ;;
    --debug) DEBUG=true; set -x; shift ;;
    --parallel) PARALLEL_JOBS="${2:-1}"; shift 2 ;;
    --rotate-logs) LOG_ROTATE_KEEP="${2:-5}"; shift 2 ;;
    -h|--help)
      cat <<EOF
Usage: $0 [--dry-run] [--verbose] [--debug] [--parallel N] [--rotate-logs N]
Options:
  --dry-run       Print actions that would be performed (no destructive actions)
  --verbose       Enable verbose logging
  --debug         Enable shell debug tracing
  --parallel N    Run up to N builds in parallel (default 1)
  --rotate-logs N Keep N rotated logs per platform (default 5)
EOF
      exit 0
      ;;
    *)
      log_warn "Unknown option: $1"
      shift
      ;;
  esac
done

# ---------------------------
# Create layout
# ---------------------------
mkdir -p "${LIB_DIR}" "${SCRIPTS_DIR}" "${LOG_DIR}" "${DIST_DIR}"
: > "${MASTER_LOG}"

# ---------------------------
# Environment loader (safe)
# ---------------------------
load_env_file() {
  if [[ -f "${ENV_FILE}" ]]; then
    log "Loading .env (sensitive values are not printed)"
    # shellcheck disable=SC1090
    set -o allexport
    # Use a safe parse: ignore blank and comments
    # Note: do not echo contents
    # load with envsubst-safe manner
    while IFS= read -r line || [ -n "$line" ]; do
      if [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]]; then
        continue
      fi
      # export line after simple safety check (no backticks)
      if [[ "$line" =~ [\`$'\n'] ]]; then
        log_warn "Skipping suspicious line in .env"
        continue
      fi
      export "$line"
    done < "${ENV_FILE}"
    set +o allexport
  else
    log "No .env file found (this is normal). Use environment variables or a secret manager in production."
  fi
}
load_env_file

# ---------------------------
# Helper libs generation (idempotent)
# ---------------------------
write_lib_files() {
  log "Installing helper libraries into ${LIB_DIR}..."

  cat > "${LIB_DIR}/logging.sh" <<'LIBLOG'
#!/usr/bin/env bash
# logging.sh - leveled logging helpers (no secrets printed)
set -Eeuo pipefail
log_ts() { date -u '+%Y-%m-%dT%H:%M:%SZ'; }
log_info()    { printf "%s [INFO]    %s\n" "$(log_ts)" "$*"; }
log_warn()    { printf "%s [WARN]    %s\n" "$(log_ts)" "$*" >&2; }
log_error()   { printf "%s [ERROR]   %s\n" "$(log_ts)" "$*" >&2; }
log_success() { printf "%s [SUCCESS] %s\n" "$(log_ts)" "$*"; }
LIBLOG

  chmod 644 "${LIB_DIR}/logging.sh"

  cat > "${LIB_DIR}/error_handling.sh" <<'ERRHAND'
#!/usr/bin/env bash
# error_handling.sh - trap-based error handler
set -Eeuo pipefail
error_handler() {
  local lineno=${1:-unknown}
  local msg=${2:-"Script error"}
  printf "%s [FATAL] %s (line: %s)\n" "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "${msg}" "${lineno}" >&2
  # allow caller to implement cleanup: call a function named on_error if present
  if declare -f on_error >/dev/null 2>&1; then
    on_error "${lineno}" "${msg}" || true
  fi
  exit 1
}
trap 'error_handler ${LINENO} "$BASH_COMMAND"' ERR
trap 'error_handler ${LINENO} "SIGINT or termination received"' INT TERM
ERRHAND

  chmod 644 "${LIB_DIR}/error_handling.sh"

  cat > "${LIB_DIR}/utils.sh" <<'UTILS'
#!/usr/bin/env bash
# utils.sh - miscellaneous helpers: retry, checksum, rotate logs
set -Eeuo pipefail

# retry a command N times with delay
retry() {
  local -r -i max=${1:-3}; shift
  local -r cmd="$*"
  local -i i=0
  local rc=0
  until [ $i -ge $max ]; do
    if eval "${cmd}"; then
      return 0
    fi
    rc=$?
    i=$((i+1))
    sleep 2
  done
  return $rc
}

# compute checksums in dir (portable macOS/linux)
checksum_dir() {
  local dir="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    (cd "$dir" && sha256sum * > CHECKSUMS.txt) || true
  else
    # macOS fallback
    (cd "$dir" && shasum -a 256 * > CHECKSUMS.txt) || true
  fi
}

# create a dummy detached signature for every file (stub - replace in CI with real HSM/GPG)
sign_artifacts_stub() {
  local dir="$1"
  for f in "$dir"/*; do
    if [[ -f "$f" ]]; then
      printf "SIGNATURE-PLACEHOLDER for %s\n" "$(basename "$f")" > "${f}.sig" || true
    fi
  done
}

# rotate logs: keep last N files for a given prefix
rotate_logs() {
  local logfile="$1"
  local keep="${2:-5}"
  local dir; dir="$(dirname "$logfile")"
  local base; base="$(basename "$logfile")"
  # list matching logs in time-desc order and delete older than keep
  ls -1t "${dir}/${base}"* 2>/dev/null | sed -e "1,${keep}d" | xargs -r rm -f --
}
UTILS

  chmod 644 "${LIB_DIR}/utils.sh"

  log "Helper libraries written."
}

# ---------------------------
# Generate platform script stubs (idempotent)
# ---------------------------
write_platform_stubs() {
  log "Creating platform build stubs (scripts/) for ${#PLATFORMS[@]} platforms..."

  for p in "${PLATFORMS[@]}"; do
    # convert underscores to hyphenated script names for readability
    script="${SCRIPTS_DIR}/build_${p}.sh"
    if [[ -f "${script}" ]]; then
      log_debug "Platform script exists, skipping: ${script}"
      continue
    fi

    cat > "${script}" <<EOF
#!/usr/bin/env bash
# /*
#  * Copyright © 2025 Devin B. Royal.
#  * All Rights Reserved.
#  */
#
# build_${p}.sh - Platform build stub for ${p}
# - Replace placeholder sections with real build/test/package/deploy commands
#
set -Eeuo pipefail
SCRIPT_DIR="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="\$(cd "\${SCRIPT_DIR}/.." && pwd)"
. "\${ROOT_DIR}/lib/logging.sh"
. "\${ROOT_DIR}/lib/error_handling.sh"
. "\${ROOT_DIR}/lib/utils.sh"

PLATFORM="${p}"
LOGFILE="\${ROOT_DIR}/logs/\${PLATFORM}.log"
DISTDIR="\${ROOT_DIR}/dist/\${PLATFORM}"
mkdir -p "\${DISTDIR}"

log_info "Starting build stub for \${PLATFORM} (safe skeleton). Logs: \${LOGFILE}"

# Example build steps — extend for real implementations:
# 1) Validate environment
# 2) Build Java component (mvn)
# 3) Build Python component (venv, pip wheel)
# 4) Run unit tests
# 5) Build Docker images (optional)
# 6) Package artifacts into dist/<platform>/
# 7) Produce checksums & signatures

echo "1) Validate environment" >> "\${LOGFILE}" 2>&1
# existance checks (non-fatal)
command -v python3 >/dev/null 2>&1 || log_warn "python3 not found; skip python build"
command -v mvn >/dev/null 2>&1 || log_warn "mvn not found; skip java build"
command -v docker >/dev/null 2>&1 || log_warn "docker not found; skip docker builds"

# Placeholder: create a dummy artifact to demonstrate packaging
DUMMY_ARTIFACT="\${DISTDIR}/\${PLATFORM}-artifact-${TIMESTAMP}.txt"
printf "Platform: %s\nBuilt: %s\nNotes: placeholder artifact\n" "\${PLATFORM}" "\$(date -u '+%Y-%m-%dT%H:%M:%SZ')" > "\${DUMMY_ARTIFACT}"

# Generate checksums and signatures (stub)
checksum_dir "\${DISTDIR}"
sign_artifacts_stub "\${DISTDIR}"

log_success "Completed build stub for \${PLATFORM}. Artifacts: \${DISTDIR}"
# /*
#  * Copyright © 2025 Devin B. Royal.
#  * All Rights Reserved.
#  */
EOF

    chmod +x "${script}"
    log_debug "Wrote stub: ${script}"
  done

  log "Platform build stubs created."
}

# ---------------------------
# Bootstrap helper libs and stubs
# ---------------------------
write_lib_files
write_platform_stubs

# ---------------------------
# Source helpers
# ---------------------------
# shellcheck disable=SC1091
. "${LIB_DIR}/logging.sh"
# shellcheck disable=SC1091
. "${LIB_DIR}/error_handling.sh"
# shellcheck disable=SC1091
. "${LIB_DIR}/utils.sh"

# ---------------------------
# Internal: run single platform script with robust capture
# ---------------------------
run_platform() {
  local platform="$1"
  local script="${SCRIPTS_DIR}/build_${platform}.sh"
  local logfile="${LOG_DIR}/${platform}.${TIMESTAMP}.log"
  mkdir -p "$(dirname "$logfile")"

  if [[ ! -x "${script}" ]]; then
    log_error "Missing or non-executable platform script: ${script}"
    return 2
  fi

  log_info "Launching build for ${platform} (log: ${logfile})"
  if $DRY_RUN; then
    log_info "[DRY RUN] Would execute: ${script}"
    return 0
  fi

  # Execute with retries
  local try_cmd
  try_cmd="bash \"${script}\""
  local attempt=0
  local last_rc=0
  while (( attempt <= RETRIES )); do
    if bash -c "${script}" >> "${logfile}" 2>&1; then
      log_success "Platform ${platform} completed successfully."
      # Post-actions: produce top-level checksums and signature stubs for platform dist
      if [[ -d "${DIST_DIR}/${platform}" ]]; then
        checksum_dir "${DIST_DIR}/${platform}"
        sign_artifacts_stub "${DIST_DIR}/${platform}"
      fi
      return 0
    else
      last_rc=$?
      log_warn "Platform ${platform} failed on attempt $((attempt+1))/$((RETRIES+1)). rc=${last_rc}"
      attempt=$((attempt+1))
      sleep "${SLEEP_BETWEEN_RETRIES}"
    fi
  done

  log_error "Platform ${platform} failed after $((RETRIES+1)) attempts. See ${logfile}"
  return ${last_rc}
}

# ---------------------------
# Executor: orchestrate platforms (supports limited parallelism)
# ---------------------------
export -f run_platform log_info log_debug log_error log_success checksum_dir sign_artifacts_stub

run_all_serial() {
  local failures=0
  for p in "${PLATFORMS[@]}"; do
    if ! run_platform "${p}"; then
      failures=$((failures+1))
    fi
  done
  return $failures
}

run_all_parallel() {
  # simple parallel queue using background jobs and wait
  local -i max_jobs="${PARALLEL_JOBS}"
  local -i running=0
  local failures=0
  for p in "${PLATFORMS[@]}"; do
    run_platform "${p}" &
    running=$((running+1))
    if (( running >= max_jobs )); then
      wait -n || true
      running=$((running-1))
    fi
  done
  # wait for remaining
  wait || true
  # For simplicity, check logs for "failed" lines to approximate failures
  for p in "${PLATFORMS[@]}"; do
    if grep -qi "failed" "${LOG_DIR}/${p}."* 2>/dev/null || grep -qi "error" "${LOG_DIR}/${p}."* 2>/dev/null; then
      failures=$((failures+1))
    fi
  done
  return $failures
}

# ---------------------------
# Main orchestration
# ---------------------------
main() {
  log "Starting orchestrator (timestamp: ${TIMESTAMP})"
  log "Root: ${ROOT_DIR}"
  log "Platforms: ${PLATFORMS[*]}"
  log "DIST_DIR: ${DIST_DIR}"
  log "Logs: ${LOG_DIR}"
  log "DRY_RUN: ${DRY_RUN}"
  log "VERBOSE: ${VERBOSE}"
  log "PARALLEL_JOBS: ${PARALLEL_JOBS}"

  # Preconditions checks
  local missing_tools=()
  if ! command -v bash >/dev/null 2>&1; then missing_tools+=("bash"); fi
  if ! command -v python3 >/dev/null 2>&1; then log_warn "python3 not found (python builds will be skipped)"; fi
  if ! command -v mvn >/dev/null 2>&1; then log_warn "mvn not found (Java builds will be skipped)"; fi
  if ! command -v docker >/dev/null 2>&1; then log_warn "docker not found (docker image builds will be skipped)"; fi

  if ((${#missing_tools[@]} > 0)); then
    log_error "Missing required tools: ${missing_tools[*]}. Aborting."
    return 3
  fi

  # Choose serial or parallel execution
  if (( PARALLEL_JOBS <= 1 )); then
    log "Running builds serially"
    run_all_serial
    rc=$?
  else
    log "Running builds with up to ${PARALLEL_JOBS} parallel jobs"
    run_all_parallel
    rc=$?
  fi

  if [[ "${rc}" -ne 0 ]]; then
    log_error "One or more platform builds failed (rc=${rc}). Check logs in ${LOG_DIR}"
  else
    log_success "All platform builds finished successfully."
  fi

  # Rotate logs per platform
  for p in "${PLATFORMS[@]}"; do
    rotate_logs "${LOG_DIR}/${p}.${TIMESTAMP}.log" "${LOG_ROTATE_KEEP}"
  done

  # Create top-level archive
  if $DRY_RUN; then
    log "[DRY RUN] Skipping artifact packaging"
  else
    ZIPNAME="${ROOT_DIR}/forensic_builds_${TIMESTAMP}.zip"
    log "Packaging dist/ into ${ZIPNAME}"
    (cd "${DIST_DIR}" && zip -r "${ZIPNAME}" .) >> "${MASTER_LOG}" 2>&1 || log_warn "zip not available or failed"
    # compute checksum of zip
    if command -v sha256sum >/dev/null 2>&1; then
      sha256sum "${ZIPNAME}" > "${ZIPNAME}.sha256" || true
    else
      shasum -a 256 "${ZIPNAME}" > "${ZIPNAME}.sha256" || true
    fi
    # create signature stub
    printf "SIGNATURE-PLACEHOLDER for %s\n" "$(basename "${ZIPNAME}")" > "${ZIPNAME}.sig" || true
    log "Packaging complete: ${ZIPNAME}"
  fi

  log "Orchestration complete. Master log: ${MASTER_LOG}"
  return ${rc}
}

# allow cleanup hook
on_error() {
  local lineno="$1"
  local msg="$2"
  log_error "Cleaning up after error at ${lineno}: ${msg}"
  # Add additional cleanup tasks if needed
}

# Run main
main "$@"

# /*
#  * Copyright © 2025 Devin B. Royal.
#  * All Rights Reserved.
#  */