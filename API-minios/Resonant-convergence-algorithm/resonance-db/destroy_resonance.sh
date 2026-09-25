#!/usr/bin/env bash
# © 2025 Devin B. Royal, Denton County, Texas — All Rights Reserved.
# Proprietary and Confidential. No license granted. Unauthorized use prohibited.
# Signature: M3hl@n! // GOT UM. // Originality‑First Data Rituals

set -euo pipefail

echo "[RITUAL] GOT UM. — Initiating teardown of Resonance Graph Database"

PROJECT="resonance-db"

# Stop Docker Compose cluster if running
if [ -f "$PROJECT/compose/docker-compose.yaml" ]; then
  echo "[ANOMALY] Checking for Docker Compose cluster..."
  docker compose -f "$PROJECT/compose/docker-compose.yaml" down || echo "[INFO] No Compose cluster active."
fi

# Remove Helm release if installed
if helm status resonance-db >/dev/null 2>&1; then
  echo "[RITUAL] Removing Helm release..."
  helm uninstall resonance-db || echo "[INFO] Helm release not found."
fi

# Clean local dev binary
if [ -f "$PROJECT/bin/resonance-db" ]; then
  echo "[RITUAL] Removing local dev binary..."
  rm -f "$PROJECT/bin/resonance-db"
fi

# Preserve logs and temporal layers
if [ -d "$PROJECT/logs" ]; then
  echo "[SUCCESS] Logs preserved at $PROJECT/logs"
fi
if [ -d "$PROJECT/temporal_layers" ]; then
  echo "[SUCCESS] Temporal layers preserved at $PROJECT/temporal_layers"
fi

# Optionally clean data (but keep provenance)
if [ -d "$PROJECT/data" ]; then
  echo "[RITUAL] Cleaning local data store but preserving provenance..."
  mv "$PROJECT/data" "$PROJECT/data_preserved_$(date +%s)"
fi

echo "[SIGNATURE] M3hl@n! — Teardown complete — © 2025 Devin B. Royal, Denton County, Texas — All Rights Reserved."
echo "[NEXT FUTURE] You can now rebuild fresh with ./bootstrap_resonance.sh"
