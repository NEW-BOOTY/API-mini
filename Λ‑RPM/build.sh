#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# 🎩  PHCSystem – Prime Harmonics Calculus  🎩
#    Λ‑RPM | Spectral Primes | Zero Locator | Visualiser
#
#  Copyright © 2025 Devin B. Royal. All Rights Reserved.
# -----------------------------------------------------------------------------
#  This script compiles, tests, packages, and optionally deploys the
#  complete PHCSystem using Bazel.  It is the one command you need to turn the
#  hidden architecture of primes into a runnable reality.
# -----------------------------------------------------------------------------

set -euo pipefail
IFS=$'\n\t'

# ------------------------------  Colours  -----------------------------------
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly MAGENTA='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m' # No Colour

# ------------------------------  Art  ----------------------------------------
function banner() {
    clear
    echo -e "${MAGENTA}${BOLD}"
    cat << "EOF"
     ______________________________________________________
    |                                                      |
    |   ██████╗ ██╗  ██╗ ██████╗███████╗██╗   ██╗███████╗████████╗███████╗███╗   ███╗
    |   ██╔══██╗██║  ██║██╔════╝██╔════╝╚██╗ ██╔╝██╔════╝╚══██╔══╝██╔════╝████╗ ████║
    |   ██████╔╝███████║██║     ███████╗ ╚████╔╝ ███████╗   ██║   █████╗  ██╔████╔██║
    |   ██╔═══╝ ██╔══██║██║     ╚════██║  ╚██╔╝  ╚════██║   ██║   ██╔══╝  ██║╚██╔╝██║
    |   ██║     ██║  ██║╚██████╗███████║   ██║   ███████║   ██║   ███████╗██║ ╚═╝ ██║
    |   ╚═╝     ╚═╝  ╚═╝ ╚═════╝╚══════╝   ╚═╝   ╚══════╝   ╚═╝   ╚══════╝╚═╝     ╚═╝
    |                                                      |
    |   Λ‑Calculus of Resonant Prime Manifolds               |
    |______________________________________________________|
EOF
    echo -e "${NC}"
    echo -e "${CYAN}${BOLD}            🏛️  Mathematics worthy of the Gods  🏛️${NC}\n"
}

# ---------------------------  Helper functions  -------------------------------
function info() {
    echo -e "${GREEN}[INFO]${NC}  $*"
}

function warn() {
    echo -e "${YELLOW}[WARN]${NC}  $*"
}

function error() {
    echo -e "${RED}[ERROR]${NC} $*"
    exit 1
}

function section() {
    echo -e "\n${BLUE}══════════════════════════════════════════════════════════════════${NC}"
    echo -e "${BOLD}${BLUE}  $*  ${NC}"
    echo -e "${BLUE}══════════════════════════════════════════════════════════════════${NC}\n"
}

# ----------------------------  Prerequisites  ---------------------------------
function check_prereqs() {
    section "🔍 Checking prerequisites ..."

    if ! command -v java &>/dev/null; then
        error "Java is not installed.  Please install Java 11+."
    fi

    java_ver=$(java -version 2>&1 | awk -F '"' '/version/ {print $2}')
    info "Found Java: $java_ver"

    if ! command -v bazel &>/dev/null; then
        error "Bazel is not installed.  Please install Bazel 6.0+ (https://bazel.build)."
    fi

    bazel_ver=$(bazel --version | awk '{print $3}')
    info "Found Bazel: $bazel_ver"

    # Check minimal Java version (11)
    major=$(echo "$java_ver" | cut -d'.' -f1)
    if [ "$major" -lt 11 ]; then
        error "Java 11 or higher required.  You have $java_ver."
    fi

    info "All prerequisites satisfied.  Let's roll! 🚀"
}

# -----------------------------  Build  ----------------------------------------
function build() {
    section "🔨 Building PHCSystem with Bazel"

    local bazel_opts=""
    if [ "${SKIP_TESTS:-false}" = "true" ]; then
        bazel_opts="--build_tests_only"
    fi

    info "Running: bazel build //... $bazel_opts"
    bazel build //... $bazel_opts || error "Bazel build failed."

    # Run tests unless skipped
    if [ "${SKIP_TESTS:-false}" != "true" ]; then
        info "Running tests: bazel test //..."
        bazel test //... || error "Tests failed."
    fi

    info "Build successful! All targets built and tested."
}

# -----------------------------  Package  --------------------------------------
function package() {
    section "📦 Packing distributable artifacts"

    local dist_dir="./dist"
    rm -rf "$dist_dir"
    mkdir -p "$dist_dir"

    # Bazel output directory (usually bazel-bin)
    local bazel_bin="bazel-bin"

    # Collect all runnable deps and jars (adjust paths to your actual targets)
    info "Collecting JARs and native binaries from Bazel outputs ..."

    # Example: copy all java_deploy.jar files (these are self‑contained executables)
    find "$bazel_bin" -name "*_deploy.jar" -exec cp {} "$dist_dir/" \;

    # If you have multiple modules, you may also copy plain jars
    find "$bazel_bin" -name "*.jar" -not -name "*_deploy.jar" -exec cp {} "$dist_dir/lib/" \; 2>/dev/null || true

    # Create a run script that uses bazel-run or direct java
    cat > "$dist_dir/run-phc.sh" << 'RUNEOF'
#!/usr/bin/env bash
# Quick launcher for Prime Harmonics Calculus (Bazel version)
# Uses bazel run for perfect dependency management, or falls back to raw java.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Choose mode: [1] PHC Interpreter  [2] PHC Visualiser  [3] Lambda Zeta Explorer"
read -p "Enter choice (1/2/3): " choice

case $choice in
    1)
        # Run via bazel (assumes target //phc-interpreter:Main)
        bazel run //phc-interpreter:Main
        ;;
    2)
        bazel run //PHC-PrimeHarmonicsCalculus:PHCLauncher
        ;;
    3)
        bazel run //phc-interpreter:LambdaExplorer
        ;;
    *)
        echo "Invalid choice" ;;
esac
RUNEOF
    chmod +x "$dist_dir/run-phc.sh"

    # Also create a standalone "direct-run" script for systems without Bazel
    cat > "$dist_dir/run-direct.sh" << 'DIRECTEOF'
#!/usr/bin/env bash
# Run without Bazel – uses pre‑packaged jars
DIRECTEOF
    echo 'java -cp "phc-interpreter-*-deploy.jar:PHC-PrimeHarmonicsCalculus-*-deploy.jar:lib/*" com.devinroyal.phc.Main' >> "$dist_dir/run-direct.sh"
    chmod +x "$dist_dir/run-direct.sh"

    info "Distribution ready in: $dist_dir"
    info "Launch with:  ./dist/run-phc.sh (requires Bazel) or ./dist/run-direct.sh (standalone)"
}

# -----------------------------  Deploy  --------------------------------------
function deploy() {
    section "🚀 Deploying PHCSystem to /opt/phcsystem"

    local install_dir="/opt/phcsystem"
    read -p "Deploy to $install_dir? (y/N) " confirm
    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
        warn "Deployment skipped."
        return
    fi

    sudo rm -rf "$install_dir"
    sudo mkdir -p "$install_dir"
    sudo cp -r dist/* "$install_dir/"
    sudo chown -R "$USER:$USER" "$install_dir"

    info "Deployed successfully!  Execute: $install_dir/run-phc.sh or $install_dir/run-direct.sh"
}

# -----------------------------  Clean  ---------------------------------------
function clean() {
    section "🧹 Cleaning workspace"
    bazel clean
    rm -rf dist/
    info "Workspace clean as a zero of ζ(s)."
}

# -----------------------------  Main  ----------------------------------------
function main() {
    banner

    SKIP_TESTS=false
    DO_CLEAN=false
    DO_DEPLOY=false

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --skip-tests) SKIP_TESTS=true ;;
            --clean)      DO_CLEAN=true ;;
            --deploy)     DO_DEPLOY=true ;;
            --help|-h)    echo "Usage: $0 [--clean] [--skip-tests] [--deploy]" ; exit 0 ;;
            *)            error "Unknown option: $1" ;;
        esac
        shift
    done

    check_prereqs

    if [ "$DO_CLEAN" = true ]; then
        clean
        exit 0
    fi

    build
    package

    if [ "$DO_DEPLOY" = true ]; then
        deploy
    fi

    section "🌈  PHCSystem is fully operational  🌈"
    echo -e "${GREEN}${BOLD}"
    cat << "EOF"
         .    .    .     .    .    .    .
       .    .    .    .    .    .    .    .
          .    .  🦄  .    .  🦄  .    .
       .    .  Λ‑RPM lives!  .    .    .
          .    .    .    .    .    .    .
       .    .    .    .    .    .    .    .
EOF
    echo -e "${NC}"
    echo -e "${CYAN}Copyright © 2025 Devin B. Royal. All Rights Reserved.${NC}"
}

# ------------------------------  Entry point  ---------------------------------
main "$@"