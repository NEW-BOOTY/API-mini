#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

set -euo pipefail
IFS=$'\n\t'

INPUT=""
OUTPUT="-"
TOP_N=20
MIN_COUNT=1

usage() {
  cat <<'USAGE'
SentinelLogLens — Bash log anomaly clustering and summarization.

Input:  Plain text log file. Lines starting with # are ignored.
Output: JSON summary with normalized clusters, severity, count, anomaly score, and example line.

Usage:
  sentinel_loglens.sh -i FILE [-o FILE] [--top N] [--min-count N]

Example:
  ./sentinel_loglens.sh -i ../../../samples/loglens/ops.log --top 5
USAGE
}

json_escape() {
  local s="$1"
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//$'\t'/\\t}
  s=${s//$'\r'/\\r}
  s=${s//$'\n'/\\n}
  printf '%s' "$s"
}

normalize_line() {
  local line="$1"
  line=$(printf '%s' "$line" | sed -E \
    -e 's/[0-9]{4}-[0-9]{2}-[0-9]{2}[T ][0-9:.+-]+Z?/<ts>/g' \
    -e 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<ip>/g' \
    -e 's/[a-fA-F0-9]{8}-[a-fA-F0-9-]{27,36}/<uuid>/g' \
    -e 's/[A-Za-z]+_[A-Za-z0-9]+/<id>/g' \
    -e 's/[0-9]+\.[0-9]+/<num>/g' \
    -e 's/[0-9]+/<num>/g' \
    -e 's/"[^"]*"/<str>/g' \
    -e "s/'[^']*'/<str>/g" \
    -e 's/[[:space:]]+/ /g')
  printf '%s' "$line" | tr '[:upper:]' '[:lower:]' | sed -E 's/^ +| +$//g'
}

severity_weight() {
  case "$1" in
    CRITICAL|FATAL|ALERT|EMERGENCY) printf '100' ;;
    ERROR) printf '75' ;;
    WARN|WARNING) printf '45' ;;
    INFO|NOTICE) printf '15' ;;
    DEBUG|TRACE) printf '5' ;;
    *) printf '20' ;;
  esac
}

extract_severity() {
  local line="$1"
  if printf '%s' "$line" | grep -Eiq '\b(CRITICAL|FATAL|ALERT|EMERGENCY)\b'; then printf 'CRITICAL'
  elif printf '%s' "$line" | grep -Eiq '\bERROR\b'; then printf 'ERROR'
  elif printf '%s' "$line" | grep -Eiq '\b(WARN|WARNING)\b'; then printf 'WARN'
  elif printf '%s' "$line" | grep -Eiq '\b(INFO|NOTICE)\b'; then printf 'INFO'
  elif printf '%s' "$line" | grep -Eiq '\b(DEBUG|TRACE)\b'; then printf 'DEBUG'
  else printf 'UNKNOWN'
  fi
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    -i|--input) INPUT="${2:-}"; shift 2 ;;
    -o|--output) OUTPUT="${2:-}"; shift 2 ;;
    --top) TOP_N="${2:-20}"; shift 2 ;;
    --min-count) MIN_COUNT="${2:-1}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [ -z "$INPUT" ] || [ ! -f "$INPUT" ]; then
  echo "Input log file is required and must exist." >&2
  usage >&2
  exit 2
fi

if ! [[ "$TOP_N" =~ ^[0-9]+$ ]] || [ "$TOP_N" -lt 1 ]; then
  echo "--top must be a positive integer." >&2
  exit 2
fi
if ! [[ "$MIN_COUNT" =~ ^[0-9]+$ ]] || [ "$MIN_COUNT" -lt 1 ]; then
  echo "--min-count must be a positive integer." >&2
  exit 2
fi

declare -A COUNTS
declare -A EXAMPLES
declare -A SEVERITIES
declare -A WEIGHTS
TOTAL=0

while IFS= read -r line || [ -n "$line" ]; do
  [ -z "${line// }" ] && continue
  case "$line" in \#*) continue ;; esac
  sev=$(extract_severity "$line")
  norm=$(normalize_line "$line")
  [ -z "$norm" ] && continue
  COUNTS["$norm"]=$(( ${COUNTS["$norm"]:-0} + 1 ))
  if [ -z "${EXAMPLES["$norm"]:-}" ]; then
    EXAMPLES["$norm"]="$line"
    SEVERITIES["$norm"]="$sev"
    WEIGHTS["$norm"]="$(severity_weight "$sev")"
  fi
  TOTAL=$((TOTAL + 1))
done < "$INPUT"

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

for key in "${!COUNTS[@]}"; do
  count=${COUNTS["$key"]}
  [ "$count" -lt "$MIN_COUNT" ] && continue
  weight=${WEIGHTS["$key"]}
  score=$(awk -v w="$weight" -v c="$count" -v total="$TOTAL" 'BEGIN { rarity=total/(c+0.75); printf "%.4f", (w * 0.70) + (rarity * 3.0) }')
  printf '%s\t%s\t%s\t%s\t%s\n' "$score" "$count" "${SEVERITIES["$key"]}" "$key" "${EXAMPLES["$key"]}" >> "$TMP"
done

emit_json() {
  local first=1 rank=0
  printf '{\n'
  printf '  "algorithm": "SentinelLogLens",\n'
  printf '  "input": "%s",\n' "$(json_escape "$INPUT")"
  printf '  "total_lines_analyzed": %s,\n' "$TOTAL"
  printf '  "clusters": [\n'
  while IFS=$'\t' read -r score count sev template example; do
    rank=$((rank + 1))
    [ "$rank" -gt "$TOP_N" ] && break
    if [ "$first" -eq 0 ]; then printf ',\n'; fi
    first=0
    printf '    {"rank": %s, "count": %s, "severity": "%s", "anomaly_score": %s, "template": "%s", "example": "%s"}' \
      "$rank" "$count" "$(json_escape "$sev")" "$score" "$(json_escape "$template")" "$(json_escape "$example")"
  done < <(sort -rn "$TMP")
  printf '\n  ]\n'
  printf '}\n'
}

if [ "$OUTPUT" = "-" ]; then
  emit_json
else
  mkdir -p "$(dirname "$OUTPUT")"
  emit_json > "$OUTPUT"
  printf 'Wrote SentinelLogLens summary to %s\n' "$OUTPUT" >&2
fi

# End of file. © 2026 Devin B. Royal. All rights reserved.
