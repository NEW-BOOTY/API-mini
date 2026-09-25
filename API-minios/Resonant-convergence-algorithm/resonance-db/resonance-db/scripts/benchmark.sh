#!/usr/bin/env bash
# © 2025 Devin B. Royal — All Rights Reserved.
set -euo pipefail
echo "[RESONANCE] Running benchmark — GOT UM."
start=$(date +%s)
for i in $(seq 1 1000); do
  curl -s localhost:8080/api/stage > /dev/null
done
end=$(date +%s)
echo "[SUCCESS] Requests: 1000 in $((end-start))s — GOT UM."
