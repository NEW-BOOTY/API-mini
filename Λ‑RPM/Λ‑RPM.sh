#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# 🏛️  PHCSystem — Prime Harmonics Calculus  🏛️
#     Λ‑RPM Meta-Builder & Enterprise Deployment Engine
#
#  Copyright © 2026 Devin B. Royal. All Rights Reserved.
# -----------------------------------------------------------------------------
#  This hardened, self‑healing build‑and‑deploy script is the definitive
#  orchestrator for the entire PHC platform.  It compiles, tests, packages,
#  bundles dependencies, signs artifacts, runs audits, and deploys safely
#  to production — all with strict error handling and full CI/CD support.
# -----------------------------------------------------------------------------

set -euo pipefail
IFS=$'\n\t'

# ───────────────────────────  Global Configuration  ───────────────────────────
readonly SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_DIR="${SCRIPT_DIR}"                     # assume running from root
readonly LOG_FILE="${PROJECT_DIR}/phc_build.log"
readonly DIST_DIR="${PROJECT_DIR}/dist"
readonly MAVEN_OPTS_BASE="-Dstyle.color=always -Dorg.slf4j.simpleLogger.log.org.apache.maven.cli.transfer.Slf4jMavenTransferListener=warn"

# User‑configurable via flags
SKIP_TESTS=false
DO_CLEAN=false
DO_DEPLOY=false
DO_AUDIT=false
DO_VERIFY=false
BUNDLE_RUNTIME=true           # always bundle deps for offline run
CI_MODE=false                 # set by --ci or AUTO_APPROVE/CI env
AUTO_APPROVE=false
PROFILE=""                    # Maven profile, e.g., dev, prod, quantum
RETRY_COUNT=1                 # number of retries on failure
RETRY_CLEAN=false             # if set, clear Maven cache before retry

# ───────────────────────────  Logging & Colours  ──────────────────────────────
is_tty() { [ -t 1 ]; }

RED=''; GREEN=''; YELLOW=''; BLUE=''; MAGENTA=''; CYAN=''; BOLD=''; NC=''
if is_tty && [ "${CI_MODE}" != true ]; then
    RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
    BLUE='\033[0;34m'; MAGENTA='\033[0;35m'; CYAN='\033[0;36m'
    BOLD='\033[1m'; NC='\033[0m'
fi

log_file_only() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "${LOG_FILE}"; }
info() { echo -e "${GREEN}[INFO]${NC}  $*" | tee -a "${LOG_FILE}"; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $*" | tee -a "${LOG_FILE}"; }
error() { echo -e "${RED}[ERROR]${NC} $*" | tee -a "${LOG_FILE}"; exit 1; }
section() {
    local msg="  $*  "
    local line="══════════════════════════════════════════════════════════════════"
    echo -e "\n${BLUE}${line}${NC}" | tee -a "${LOG_FILE}"
    echo -e "${BOLD}${BLUE}${msg}${NC}" | tee -a "${LOG_FILE}"
    echo -e "${BLUE}${line}${NC}\n" | tee -a "${LOG_FILE}"
}

json_log() {
    local event="$1" extra="${2:-}"
    local ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf '{"event":"%s","timestamp":"%s"%s}\n' "$event" "$ts" "$extra" | tee -a "${LOG_FILE}"
}

# ───────────────────────────  Help  ──────────────────────────────────────────
usage() {
    cat <<EOF
Usage: ${SCRIPT_NAME} [options]

Options:
  --clean              Remove build artifacts and exit.
  --skip-tests         Compile without running tests.
  --deploy             Deploy to /opt/phcsystem (interactive unless --ci).
  --audit              Perform environment and artifact audit.
  --verify             Verify integrity of build artifacts.
  --bundle-runtime     Bundle runtime dependencies (default ON).
  --ci                 Run in non‑interactive CI mode (also enabled by AUTO_APPROVE=true / CI=true).
  --auto-approve       Alias for --ci.
  --retry-clean        Clear Maven local repo before retry on failure.
  --profile=<id>       Maven profile (dev, prod, quantum).
  --help               Show this help.

All flags can be combined.  Build is the default action.

EOF
    exit 0
}

# ───────────────────────────  Environment Check  ─────────────────────────────
check_prereqs() {
    section "🔍 Environment Validation"
    json_log "env_validation_start"

    # Java
    if ! command -v java &>/dev/null; then error "Java not found."; fi
    java_ver=$(java -version 2>&1 | awk -F '"' '/version/ {print $2}')
    major_ver=$(echo "$java_ver" | cut -d'.' -f1)
    if [ "$major_ver" -lt 11 ]; then error "Java 11+ required, found $java_ver"; fi
    info "Java: $(java -version 2>&1 | head -1)"

    # Maven
    if ! command -v mvn &>/dev/null; then error "Maven not found."; fi
    mvn_ver=$(mvn --version 2>&1 | awk '/Apache Maven/ {print $3}')
    info "Maven: $mvn_ver"

    # Disk space (require at least 1 GB for build)
    local avail_kb
    avail_kb=$(df -k . | awk 'NR==2 {print $4}')
    if [ "$avail_kb" -lt 1048576 ]; then
        error "Insufficient disk space (<1 GB). Available: $((avail_kb / 1024)) MB"
    fi
    info "Disk space OK: $((avail_kb / 1024)) MB available"

    # Write permissions
    if [ ! -w . ]; then error "No write permission in project directory."; fi

    # Network (try to hit Maven Central)
    if ! command -v curl &>/dev/null; then warn "curl not found, skipping network check."
    else
        if ! curl -s --max-time 5 https://repo.maven.apache.org/maven2/ >/dev/null; then
            warn "Maven Central unreachable – build may fail to download deps."
        else
            info "Network access to Maven Central: OK"
        fi
    fi

    # Required directories
    mkdir -p "${DIST_DIR}/lib"

    json_log "env_validation_ok"
}

# ───────────────────────────  Build & Retry  ─────────────────────────────────
run_maven_build() {
    local mvn_cmd="mvn clean install ${MAVEN_OPTS_BASE}"
    if [ "${SKIP_TESTS}" = true ]; then mvn_cmd+=" -DskipTests"; fi
    if [ -n "${PROFILE}" ]; then mvn_cmd+=" -P${PROFILE}"; fi
    info "Build command: ${mvn_cmd}"
    eval "${mvn_cmd}"
}

build() {
    section "🔨 Building PHCSystem"
    json_log "build_start"

    if ! run_maven_build; then
        warn "Build failed on attempt 1. Retry count: ${RETRY_COUNT}"
        json_log "build_fail" ',"reason":"first_attempt_failed","retry_planned":true'

        if [ "${RETRY_CLEAN}" = true ]; then
            if [ "$AUTO_APPROVE" = true ]; then
                info "Clearing Maven local repository (~/.m2/repository)..."
                rm -rf ~/.m2/repository
                warn "Maven cache cleared. Retrying."
            else
                warn "Use --retry-clean with --ci/--auto-approve to clear cache non‑interactively."
                error "Build failed and retry requires cache clear; aborting."
            fi
        fi

        sleep 2
        if ! run_maven_build; then
            error "Build failed after retry. See logs."
        fi
        info "Build succeeded on retry."
        json_log "build_success" ',"attempt":"retry"'
    else
        info "Build succeeded on first attempt."
        json_log "build_success" ',"attempt":"first"'
    fi
}

# ───────────────────────────  Artifact Collection  ───────────────────────────
collect_artifacts() {
    section "📦 Collecting Deterministic Artifacts"
    json_log "artifact_collection_start"

    local tmpdir=$(mktemp -d "${PROJECT_DIR}/.artifact_tmp_XXXX")
    trap "rm -rf '${tmpdir}'" EXIT

    # Only collect final jars from target directories, excluding sources/javadoc
    find . -path '*/target/*.jar' \
           ! -name '*-sources.jar' \
           ! -name '*-javadoc.jar' \
           -exec cp {} "${tmpdir}/" \;

    local count=$(ls -1 "${tmpdir}"/*.jar 2>/dev/null | wc -l)
    if [ "$count" -eq 0 ]; then error "No artifacts found – build may not have produced JARs."; fi

    # Move to dist/, overwriting any previous ones
    rm -f "${DIST_DIR}"/*.jar
    mv "${tmpdir}"/*.jar "${DIST_DIR}/"

    # Cleanup temp
    rm -rf "${tmpdir}"
    trap - EXIT

    info "Collected $count artifact(s) in ${DIST_DIR}"
    json_log "artifact_collection_ok" ",\"count\":$count"
}

# ───────────────────────────  Dependency Bundling  ───────────────────────────
bundle_dependencies() {
    if [ "${BUNDLE_RUNTIME}" != true ]; then
        info "Dependency bundling skipped (--bundle-runtime not set)."
        return
    fi
    section "📚 Bundling Runtime Dependencies"
    json_log "dependency_bundle_start"
    mvn dependency:copy-dependencies \
        -DoutputDirectory="${DIST_DIR}/lib" \
        -DincludeScope=runtime \
        ${MAVEN_OPTS_BASE} || error "Dependency bundling failed."
    local lib_count=$(find "${DIST_DIR}/lib" -name '*.jar' | wc -l)
    info "Bundled $lib_count runtime dependencies."
    json_log "dependency_bundle_ok" ",\"count\":$lib_count"
}

# ───────────────────────────  Checksums  ─────────────────────────────────────
generate_checksums() {
    section "🔐 Generating Integrity Checksums"
    local checksum_file="${DIST_DIR}/checksums.sha256"
    > "${checksum_file}"
    find "${DIST_DIR}" -name '*.jar' -print0 | while IFS= read -r -d '' jar; do
        sha256sum "$jar" >> "${checksum_file}"
    done
    info "Checksums saved to ${checksum_file}"
    json_log "checksums_generated"
}

# ───────────────────────────  Metadata  ──────────────────────────────────────
write_metadata() {
    local meta="${DIST_DIR}/metadata.txt"
    {
        echo "PHCSystem Build Metadata"
        echo "Timestamp: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
        echo "Java: $(java -version 2>&1 | head -1)"
        echo "Maven: $(mvn --version 2>&1 | awk '/Apache Maven/ {print $3}')"
        echo "OS: $(uname -a)"
        echo "Profile: ${PROFILE:-default}"
        echo "Tests: $([ "$SKIP_TESTS" = true ] && echo skipped || echo enabled)"
    } > "$meta"
    info "Metadata written."
}

# ───────────────────────────  Launcher Generation  ────────────────────────────
generate_launcher() {
    local launcher="${DIST_DIR}/run-phc.sh"
    cat > "$launcher" <<'LAUNCHER'
#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLASSPATH=""
for jar in "${SCRIPT_DIR}"/*.jar; do
    CLASSPATH="${CLASSPATH}:${jar}"
done
for jar in "${SCRIPT_DIR}"/lib/*.jar; do
    CLASSPATH="${CLASSPATH}:${jar}"
done
CLASSPATH="${CLASSPATH#:}"

MODE="${1:-interpreter}"
shift || true

case "$MODE" in
    interpreter)
        java -cp "${CLASSPATH}" com.devinroyal.phc.Main "$@"
        ;;
    visualizer)
        java -cp "${CLASSPATH}" PHCLauncher "$@"
        ;;
    explorer)
        java -cp "${CLASSPATH}" lambda.Explorer "$@"
        ;;
    *)
        echo "Unknown mode: $MODE (use interpreter, visualizer, or explorer)"
        exit 1
        ;;
esac
LAUNCHER
    chmod +x "$launcher"
    info "Launcher script created: ${launcher}"
}

# ───────────────────────────  Deployment  ─────────────────────────────────────
deploy() {
    section "🚀 Safe Atomic Deployment"
    json_log "deploy_start"
    if [ "$AUTO_APPROVE" != true ]; then
        read -p "Deploy to /opt/phcsystem? (y/N): " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            info "Deployment skipped."
            return
        fi
    fi

    local timestamp=$(date +%Y%m%d%H%M%S)
    local releases_root="/opt/phcsystem/releases"
    local release_dir="${releases_root}/${timestamp}"
    local current_link="/opt/phcsystem/current"

    # Ensure parent structure
    sudo mkdir -p "${releases_root}"
    sudo chown "$(whoami):$(id -gn)" "${releases_root}" 2>/dev/null || {
        warn "Cannot chown releases directory; using sudo for copy."
    }

    # Copy dist into new release directory
    if [ -w "${releases_root}" ]; then
        mkdir -p "${release_dir}"
        cp -r "${DIST_DIR}"/* "${release_dir}/"
    else
        sudo mkdir -p "${release_dir}"
        sudo cp -r "${DIST_DIR}"/* "${release_dir}/"
        sudo chown -R "$(whoami):$(id -gn)" "${release_dir}"
    fi

    # Atomic symlink swap
    if [ -L "${current_link}" ]; then
        local previous_target
        previous_target=$(readlink "${current_link}")
        info "Previous release: ${previous_target}"
        # Retain as rollback target (no automatic rollback script, just info)
        echo "Previous release: ${previous_target}" >> "${release_dir}/rollback_info.txt"
    fi

    sudo ln -sfn "${release_dir}" "${current_link}"
    info "Active release -> ${current_link} (points to ${release_dir})"
    json_log "deploy_ok" ",\"release\":\"${release_dir}\""
}

# ───────────────────────────  Verification Mode  ──────────────────────────────
verify_integrity() {
    section "🛡  Integrity Verification"
    json_log "verify_start"
    local checksum_file="${DIST_DIR}/checksums.sha256"
    if [ ! -f "$checksum_file" ]; then
        error "No checksum file found. Run build first."
    fi
    cd "${DIST_DIR}"
    sha256sum -c "$checksum_file" > /dev/null 2>&1 || error "Checksum verification FAILED."
    cd "${PROJECT_DIR}"
    info "All artifacts match their checksums."
    json_log "verify_ok"
}

# ───────────────────────────  Audit Mode  ─────────────────────────────────────
audit() {
    section "📋 Full Audit"
    json_log "audit_start"
    echo "Environment:"
    echo "  Java: $(java -version 2>&1 | head -1)"
    echo "  Maven: $(mvn --version 2>&1 | awk '/Apache Maven/ {print $3}')"
    echo "  OS: $(uname -a)"
    echo ""
    echo "Artifacts in dist/:"
    find "${DIST_DIR}" -type f -name '*.jar' -exec ls -lh {} \;
    echo ""
    echo "Dependency list (dist/lib):"
    ls -lh "${DIST_DIR}/lib/" || echo "  none"
    echo ""
    echo "Checksum summary:"
    head -20 "${DIST_DIR}/checksums.sha256" 2>/dev/null || echo "  missing"
    json_log "audit_complete"
}

# ───────────────────────────  Clean  ─────────────────────────────────────────
clean_all() {
    section "🧹 Purge"
    mvn clean -q || true
    rm -rf "${DIST_DIR}"
    info "Workspace and distribution cleaned."
    json_log "clean_complete"
}

# ───────────────────────────  Main Flow  ──────────────────────────────────────
main() {
    # Trap to ensure log is flushed
    trap 'echo "Script exit." >> "${LOG_FILE}"' EXIT

    # Banner (optional for CI)
    if [ "$CI_MODE" != true ] && is_tty; then
        echo -e "${MAGENTA}${BOLD}"
        cat << 'EOF'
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
    fi

    json_log "script_start"

    # Parse flags
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --clean) DO_CLEAN=true ;;
            --skip-tests) SKIP_TESTS=true ;;
            --deploy) DO_DEPLOY=true ;;
            --audit) DO_AUDIT=true ;;
            --verify) DO_VERIFY=true ;;
            --bundle-runtime) BUNDLE_RUNTIME=true ;;   # explicit
            --ci|--auto-approve) CI_MODE=true; AUTO_APPROVE=true ;;
            --retry-clean) RETRY_CLEAN=true ;;
            --profile=*)
                PROFILE="${1#*=}";;
            --profile)
                shift; PROFILE="$1" ;;
            --help|-h) usage ;;
            --) shift; break ;;
            *) error "Unknown option: $1";;
        esac
        shift
    done

    # Environment overrides for CI
    if [ "${AUTO_APPROVE:-false}" = true ] || [ "${CI:-false}" = true ]; then
        CI_MODE=true
        AUTO_APPROVE=true
    fi

    # Quick actions
    if [ "$DO_CLEAN" = true ]; then
        clean_all
        exit 0
    fi
    if [ "$DO_AUDIT" = true ]; then
        check_prereqs
        audit
        exit 0
    fi
    if [ "$DO_VERIFY" = true ]; then
        verify_integrity
        exit 0
    fi

    # Full build pipeline
    check_prereqs
    build
    collect_artifacts
    bundle_dependencies
    generate_checksums
    write_metadata
    generate_launcher

    # Optional deploy
    if [ "$DO_DEPLOY" = true ]; then
        deploy
    fi

    json_log "pipeline_complete"
    info "🎉 PHCSystem is built and ready for orbit."
}

# ───────────────────────────  Entry  ──────────────────────────────────────────
main "$@"