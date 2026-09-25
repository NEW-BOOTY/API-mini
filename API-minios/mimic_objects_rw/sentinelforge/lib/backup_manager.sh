#!/usr/bin/env bash
# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

set -euo pipefail
IFS=$'\n\t'

backup_file() {
  local file="$1"
  [[ -f "$file" ]] || return 0

  local sf_root="${SENTINELFORGE_ROOT:-$HOME/sentinelforge}"
  local ts
  ts="$(date +%Y%m%d_%H%M%S)"

  local backup_root="$sf_root/backups/$ts"
  mkdir -p "$backup_root"

  local rel="${file#"$sf_root"/}"
  mkdir -p "$backup_root/$(dirname "$rel")"

  cp "$file" "$backup_root/$rel"

  printf '%s -> %s\n' "$file" "$backup_root/$rel" >> "$sf_root/backups/manifest.log"
}

# /* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
