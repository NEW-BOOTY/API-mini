#!/bin/bash
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */
set -euo pipefail

# This meta script executes all build scripts in order
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
LOG_FILE="$PROJECT_ROOT/build.log"

echo "======================================="
echo " Royal Heal SaaS Meta Builder"
echo " Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering"
echo "======================================="
echo "Logging to $LOG_FILE"
exec > >(tee -a "$LOG_FILE") 2>&1

run_script() {
    local script="$1"
    echo ">>> Running $script ..."
    if bash "$script"; then
        echo "<<< $script completed successfully."
    else
        echo "!!! $script FAILED. Aborting pipeline."
        exit 1
    fi
}

# Pre-flight checks
echo "Checking environment..."
command -v java >/dev/null 2>&1 || { echo "Java missing. Install Java 17+."; exit 1; }
command -v mvn >/dev/null 2>&1 || { echo "Maven missing. Will be installed by scripts."; }
# Docker/Podman optional but recommended
command -v docker >/dev/null 2>&1 || command -v podman >/dev/null 2>&1 || echo "No container engine found (optional)."
command -v psql >/dev/null 2>&1 || echo "PostgreSQL client not found; required for database operations."

echo "All pre-flight checks passed."

SCRIPTS=(
    "01_build_backend.sh"
    "02_build_agent.sh"
    "03_setup_auth.sh"
    "04_setup_heal_pipeline.sh"
    "05_setup_database.sh"
    "06_setup_stripe_billing.sh"
    "07_setup_observability.sh"
)

for s in "${SCRIPTS[@]}"; do
    run_script "$SCRIPT_DIR/$s"
done

echo "======================================="
echo " All modules built successfully."
echo " Next steps: configure DB, start backend, deploy agent."
echo "======================================="
# /*
#  * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
#  */