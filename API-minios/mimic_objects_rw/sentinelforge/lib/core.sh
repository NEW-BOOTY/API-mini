#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'

export SF_ROOT="${SENTINELFORGE_ROOT:-$HOME/sentinelforge}"
export SF_CONFIG_DIR="$SF_ROOT/config"
export SF_RUNTIME_DIR="$SF_ROOT/runtime"
export SF_RAW_DIR="$SF_ROOT/raw_data"
export SF_REPORT_DIR="$SF_ROOT/reports"
export SF_FINDINGS_DIR="$SF_RAW_DIR/findings"

timestamp() { date +"%Y-%m-%dT%H:%M:%S%z"; }
log_info() { printf '[%s] [INFO] %s\n' "$(timestamp)" "$*"; }
log_warn() { printf '[%s] [WARN] %s\n' "$(timestamp)" "$*" >&2; }
log_err()  { printf '[%s] [ERROR] %s\n' "$(timestamp)" "$*" >&2; }

log() {
  local msg="${*:-}"
  [[ -n "$msg" ]] || return 0
  log_info "$msg"
}

sf_load_env() {
  local env_file="${1:-$SF_ROOT/.env}"
  if [[ -f "$env_file" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "$env_file"
    set +a
  fi
}

sf_has() { command -v "$1" >/dev/null 2>&1; }

sf_json_escape() {
  python3 - "$1" <<'PY'
import json
import sys
print(json.dumps(sys.argv[1]))
PY
}

sf_require_authorized_target() {
  local target="${TARGET_URL:-}"
  if [[ -z "$target" ]]; then
    log_err "TARGET_URL is required in $SF_ROOT/.env"
    return 1
  fi
  if [[ "$target" == *"example.com"* || "$target" == *"api.example.com"* ]]; then
    log_err "Refusing placeholder target: $target"
    return 1
  fi
  case "$target" in
    http://*|https://*) ;;
    *) log_err "TARGET_URL must start with http:// or https://"; return 1 ;;
  esac
  return 0
}

sf_mkdirs() {
  mkdir -p "$SF_RUNTIME_DIR" "$SF_RAW_DIR" "$SF_REPORT_DIR" "$SF_FINDINGS_DIR"
}

sf_finding() {
  local module="$1"
  local severity="$2"
  local title="$3"
  local detail="${4:-}"
  sf_mkdirs
  local out="$SF_FINDINGS_DIR/${module}.jsonl"
  printf '{"time":%s,"module":%s,"severity":%s,"title":%s,"detail":%s}\n' \
    "$(sf_json_escape "$(timestamp)")" \
    "$(sf_json_escape "$module")" \
    "$(sf_json_escape "$severity")" \
    "$(sf_json_escape "$title")" \
    "$(sf_json_escape "$detail")" >> "$out"
}

sf_hash() {
  if sf_has shasum; then shasum -a 256 "$1" | awk '{print $1}'; else sha256sum "$1" | awk '{print $1}'; fi
}

sf_url_host() {
  python3 - "$1" <<'PY'
from urllib.parse import urlparse
import sys
print(urlparse(sys.argv[1]).netloc)
PY
}

sf_count_recent_drift() {
  local drift_file="$SF_RAW_DIR/drift_burst_count.txt"
  if [[ -f "$drift_file" ]]; then
    awk 'NF {print int($1); exit}' "$drift_file"
    return 0
  fi
  if [[ -f "$SF_REPORT_DIR/drift_report.log" ]]; then
    grep -Ec 'DRIFT|LOGIC DRIFT|VISUAL DRIFT|SEMANTIC DRIFT' "$SF_REPORT_DIR/drift_report.log" || true
    return 0
  fi
  echo 0
}

sf_tool_status_json() {
  local output="$SF_RAW_DIR/tool_status.json"
  python3 - "$output" <<'PY'
import json
import shutil
import sys
tools = ["bash", "python3", "curl", "jq", "node", "npm", "ollama", "nuclei", "docker"]
data = {tool: bool(shutil.which(tool)) for tool in tools}
with open(sys.argv[1], "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, sort_keys=True)
PY
}

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
