#!/usr/bin/env bash
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
set -Eeuo pipefail
IFS=$'\n\t'

echo "=== Running generate_nmar.sh ==="
./generate_nmar_enterprise.sh

echo "=== Running generate_nmar_enterprise.sh ==="
./extend_nmar_infra.sh

echo "=== Running extend_nmar_finalize.sh ==="
./extend_nmar_final.sh

echo "All NMAR scripts completed successfully."
