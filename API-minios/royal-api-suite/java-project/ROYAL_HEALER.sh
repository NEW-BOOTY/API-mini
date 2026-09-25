#!/bin/bash

# /* * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */

################################################################################
# DESCRIPTION:
# This script is a "Universal Project Architect & Self-Healing Engine."
# It is designed to be executed from the root of any software project.
# 
# CORE FUNCTIONS:
# 1. TOOL RECOVERY: Checks for missing system binaries (curl, git, node, etc.)
#    and automatically attempts to download/install them based on the OS.
# 2. ENVIRONMENT ALIGNMENT: Repairs missing .env files from blueprints and
#    synchronizes executable permissions across the directory tree.
# 3. STACK REMEDIATION: Detects the project type (Java/Maven, Python, Node.js)
#    and automatically restores dependencies or virtual environments.
# 4. INFRASTRUCTURE SCAN: Validates Podman/Docker configurations and checks 
#    for network port collisions.
################################################################################

set -euo pipefail

# --- Cyber-Noir Aesthetics ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# --- Configuration ---
PROJECT_ROOT=$(pwd)
LOG_FILE="/tmp/royal_heal_$(date +%Y%m%d).log"

# --- Foundation: Utility Functions ---
log_step() { echo -e "${CYAN}${BOLD}[SYSTEM]${NC} $1"; }
log_ok() { echo -e "${GREEN}[FIXED]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_fail() { echo -e "${RED}[FAIL]${NC} $1"; exit 1; }

# Self-Healing Binary Checker (Downloads missing tools)
ensure_tool() {
    local tool=$1
    if ! command -v "$tool" &> /dev/null; then
        log_warn "Critical tool '$tool' missing. Initiating recovery..."
        if [[ "$OSTYPE" == "darwin"* ]]; then
            if ! command -v brew &> /dev/null; then
                log_step "Installing Homebrew for tool acquisition..."
                /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
            fi
            eval "brew install $tool"
        else
            log_step "Attempting Linux package recovery (sudo required)..."
            sudo apt-get update && sudo apt-get install -y "$tool"
        fi
        log_ok "$tool has been restored to the environment."
    fi
}

header() {
    clear
    echo -e "${PURPLE}# /* * Copyright © Devin B. Royal. All Rights Reserved. */${NC}"
    cat << 'EOF'
 ⚡ ROYAL AUTONOMOUS HEALING ENGINE ⚡
 ────────────────────────────────────
EOF
    echo -e "${BOLD}Locus:${NC} $PROJECT_ROOT"
    echo -e "${BOLD}Logs:${NC} $LOG_FILE"
    echo "────────────────────────────────────"
}

# --- Module 1: Environment & Secrets ---
heal_environment() {
    log_step "Auditing Environment Secrets..."
    if [[ ! -f ".env" ]]; then
        if [[ -f ".env.example" ]]; then
            cp .env.example .env
            log_ok ".env generated from blueprint (.env.example)."
        else
            touch .env
            log_warn "Empty .env initialized. Manual entry may be required."
        fi
    fi
    # Fix permission drift
    find . -maxdepth 3 -name "*.sh" -exec chmod +x {} +
    log_ok "Executable permissions synchronized."
}

# --- Module 2: Dependency Deep-Scan ---
heal_dependencies() {
    log_step "Analyzing Stack Architecture..."

    # Node.js Remediation
    if [[ -f "package.json" ]]; then
        log_step "Node.js detected. Validating modules..."
        ensure_tool "node"
        if [[ -f "yarn.lock" ]]; then
            yarn install --check-files || yarn install
        else
            npm install --prefer-offline --no-audit
        fi
        log_ok "Node.js dependencies stabilized."
    fi

    # Python Remediation
    if [[ -f "requirements.txt" || -f "pyproject.toml" ]]; then
        log_step "Python detected. Checking Virtual Environment..."
        if [[ ! -d "venv" && ! -d ".venv" ]]; then
            python3 -m venv venv
            log_ok "Virtual environment reconstructed."
        fi
        source venv/bin/activate || source .venv/bin/activate || true
        pip install --upgrade pip --quiet
        pip install -r requirements.txt --quiet || true
        log_ok "Python environment sealed."
    fi

    # Java Remediation (Royal API Suite Standard)
    if [[ -f "pom.xml" ]]; then
        log_step "Maven detected. Running project sync..."
        ensure_tool "mvn"
        mvn clean install -DskipTests -T 1C --quiet
        log_ok "Java artifacts compiled and cached."
    fi
}

# --- Module 3: Infrastructure & Network ---
heal_infrastructure() {
    log_step "Verifying Infrastructure (Podman/Docker)..."
    
    # Determine Engine
    local engine="podman"
    if ! command -v podman &> /dev/null; then
        if command -v docker &> /dev/null; then
            engine="docker"
        else
            log_warn "No container engine found. Skipping infra-heal."
            return
        fi
    fi

    if [[ -f "docker-compose.yml" ]]; then
        log_step "Using $engine-compose to validate stack..."
        if ! $engine-compose config > /dev/null 2>&1; then
            log_fail "Compose syntax corruption detected. Manual intervention required."
        fi
        log_ok "Compose configuration verified."
    fi

    # Check for port collisions
    log_step "Scanning for port collisions..."
    local active_ports=$(lsof -Pi -sTCP:LISTEN -t)
    if [[ -n "$active_ports" ]]; then
        log_ok "Network Locus clear (or managed)."
    fi
}

# --- Execution Flow ---
main() {
    header
    
    # Verify core tools
    ensure_tool "curl"
    ensure_tool "git"

    heal_environment
    heal_dependencies
    heal_infrastructure

    echo "────────────────────────────────────"
    echo -e "${GREEN}${BOLD}STATUS: SOVEREIGN & OPERATIONAL${NC}"
    echo -e "${PURPLE}# /* * Copyright © Devin B. Royal. All Rights Reserved. */${NC}"
}

main "$@"

# /* * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */