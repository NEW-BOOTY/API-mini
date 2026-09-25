#!/usr/bin/env bash
# =============================================================================
# API FACTORY - DESIGNER
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================

set -euo pipefail

ROYALTY_COPYRIGHT_TEXT="Copyright © Devin B. Royal. All Rights Reserved."
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="${BASE_DIR:-$SCRIPT_DIR/.factory_state}"
SPECS_DIR="$BASE_DIR/specs"
LOCKS_DIR="$BASE_DIR/locks"
LOGS_DIR="$BASE_DIR/logs"
LOG_FILE="$LOGS_DIR/api_designer.log"
GENERATE_COUNT="${GENERATE_COUNT:-3}"

mkdir -p "$SPECS_DIR" "$LOCKS_DIR" "$LOGS_DIR"

log() {
  local level="${2:-INFO}"
  printf '[%s] [%s] %s\n' "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" "$level" "$1" | tee -a "$LOG_FILE"
}

require_runtime() {
  if ! command -v python3 >/dev/null 2>&1; then
    log "python3 is required to generate valid JSON specs." "ERROR"
    exit 1
  fi
}

acquire_lock() {
  local lock_dir="$LOCKS_DIR/designer.lock"
  local lock_pid_file="$lock_dir/pid"
  if ! mkdir "$lock_dir" 2>/dev/null; then
    if [[ -f "$lock_pid_file" ]]; then
      local lock_pid
      lock_pid="$(cat "$lock_pid_file" 2>/dev/null || true)"
      if [[ "$lock_pid" =~ ^[0-9]+$ ]] && ! kill -0 "$lock_pid" 2>/dev/null; then
        log "Removing stale designer lock for PID $lock_pid." "WARN"
        rm -rf "$lock_dir"
        mkdir "$lock_dir"
      else
        log "Another designer instance is already running. Exiting." "WARN"
        exit 0
      fi
    else
      log "Removing stale designer lock without PID metadata." "WARN"
      rm -rf "$lock_dir"
      mkdir "$lock_dir"
    fi
  fi
  printf '%s\n' "$$" > "$lock_pid_file"
  if [[ ! -d "$lock_dir" ]]; then
    log "Another designer instance is already running. Exiting." "WARN"
    exit 0
  fi
  trap "rm -rf '$lock_dir'" EXIT
}

generate_specs() {
  python3 - "$SPECS_DIR" "$GENERATE_COUNT" "$ROYALTY_COPYRIGHT_TEXT" <<'PY'
import json
import random
import re
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

specs_dir = Path(sys.argv[1])
count = int(sys.argv[2])
copyright_text = sys.argv[3]

names = ["Orion", "Helix", "Vertex", "Nimbus", "Atlas", "Nova", "Apex", "Horizon", "Pulse", "Nexus"]
domains = ["Payments", "Logistics", "Analytics", "Identity", "Billing", "Inventory", "Compliance", "Risk"]
languages = ["python", "java"]

def slugify(value: str) -> str:
    value = value.lower().strip()
    value = re.sub(r"[^a-z0-9]+", "-", value)
    return value.strip("-")

for index in range(count):
    now = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    suffix = f"{int(time.time())}-{random.randint(1000, 9999)}-{index + 1}"
    domain = random.choice(domains)
    product = random.choice(names)
    language = languages[index % len(languages)]
    name = f"{product} {domain} API"
    slug = slugify(f"{product}-{domain}-{suffix}")
    spec = {
        "copyright": copyright_text,
        "api": {
            "name": name,
            "slug": slug,
            "version": "1.0.0",
            "business_domain": domain,
            "language": language,
            "description": f"Production-grade {domain} API for {name}.",
            "base_path": f"/api/v1/{slug}",
            "generated_at": now,
        },
        "security": {
            "api_key_header": "X-API-Key",
            "rate_limit_per_minute": 120,
            "cors_origins": ["http://localhost:3000", "http://localhost:8080"],
        },
        "resources": [
            {
                "name": "Item",
                "route": "items",
                "fields": [
                    {"name": "id", "type": "string", "required": True},
                    {"name": "name", "type": "string", "required": True},
                    {"name": "status", "type": "string", "required": True},
                    {"name": "created_at", "type": "string", "required": True},
                ],
            }
        ],
    }
    output = specs_dir / f"{slug}.json"
    output.write_text(json.dumps(spec, indent=2) + "\n", encoding="utf-8")
    print(output)
PY
}

main() {
  require_runtime
  acquire_lock
  log "Designer started. GENERATE_COUNT=$GENERATE_COUNT"
  generate_specs | while IFS= read -r spec; do
    log "Created spec: $spec"
  done
  log "Designer complete."
}

main "$@"

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
