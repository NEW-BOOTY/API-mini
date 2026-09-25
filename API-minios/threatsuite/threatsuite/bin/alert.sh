#!/usr/bin/env bash
set -Eeuo pipefail
msg="${1:-No message}"
printf '{"alert":"%s","ts":"%s"}\n' "$msg" "$(date -u +'%Y-%m-%dT%H:%M:%SZ')"
