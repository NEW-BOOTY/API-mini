#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

set -euo pipefail
input="$(cat)"
license="${LICENSE_KEY:-}"
if [[ "$license" != "DEVIN-ROYAL-ENTERPRISE-2026" && "$license" != "JAVA1KIND-MARKETPLACE-DEMO-KEY" ]]; then
  printf '{"error":"missing_or_invalid_license_key"}\n'
  exit 1
fi
capacity="$(printf '%s' "$input" | sed -n 's/.*"capacity"[[:space:]]*:[[:space:]]*\([0-9]\+\).*/\1/p')"
capacity="${capacity:-100}"
tenants="$(printf '%s' "$input" | grep -o '"tenant"[[:space:]]*:[[:space:]]*"[^"]*"\|"demand"[[:space:]]*:[[:space:]]*[0-9]\+' | sed 's/[{}"]//g')"
mapfile -t lines <<< "$tenants"
declare -a names demands grants
current=""
total_weight=0
for line in "${lines[@]}"; do
  key="${line%%:*}"
  val="$(echo "${line#*:}" | xargs)"
  if [[ "$key" == "tenant" ]]; then current="$val"; fi
  if [[ "$key" == "demand" && -n "$current" ]]; then
    names+=("$current"); demands+=("$val"); total_weight=$((total_weight + val)); current=""
  fi
done
printf '{"algorithm":"QuotaFairDynamicThrottle","capacity":%s,"allocations":[' "$capacity"
for i in "${!names[@]}"; do
  grant=$(( demands[i] * capacity / (total_weight > 0 ? total_weight : 1) ))
  [[ "$grant" -gt "${demands[i]}" ]] && grant="${demands[i]}"
  [[ "$i" -gt 0 ]] && printf ','
  printf '{"tenant":"%s","demand":%s,"granted":%s,"policy":"weighted_fair_share"}' "${names[i]}" "${demands[i]}" "$grant"
done
printf ']}\n'

# End of file. © 2026 Devin B. Royal. All rights reserved.
