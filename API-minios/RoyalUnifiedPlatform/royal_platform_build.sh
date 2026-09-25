#!/usr/bin/env bash
# Copyright © 2026 Devin B. Royal. All Rights Reserved.
# royal_platform_build.sh — RoyalUnifiedPlatform root orchestrator
# Idempotent, fail-fast, safe to rerun.
set -Eeuo pipefail

COPYRIGHT="Copyright © 2026 Devin B. Royal. All Rights Reserved."
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="${ROOT_DIR}/.venv"
BUILD_DIR="${ROOT_DIR}/build"
DIST_DIR="${ROOT_DIR}/dist"

if [[ -z "${PYTHON_BIN:-}" ]]; then
  if command -v python3.12 >/dev/null 2>&1; then
    PYTHON_BIN="python3.12"
  elif command -v python3.11 >/dev/null 2>&1; then
    PYTHON_BIN="python3.11"
  elif command -v python3.10 >/dev/null 2>&1; then
    PYTHON_BIN="python3.10"
  else
    PYTHON_BIN="python3"
  fi
fi

# ── Helpers ────────────────────────────────────────────────────────────────────
die() { echo "ERROR: $*" >&2; exit 1; }
info() { echo "[RoyalUnifiedPlatform] $*"; }
ok() { echo "[RoyalUnifiedPlatform] ✓ $*"; }

ensure_python() {
  command -v "${PYTHON_BIN}" >/dev/null 2>&1 || die "Python interpreter not found. Set PYTHON_BIN or install Python 3.10+."
}

ensure_python_version() {
  "${PYTHON_BIN}" - <<'PY' || die "Python 3.10+ is required. Set PYTHON_BIN to a newer interpreter (e.g. PYTHON_BIN=python3.12)."
import sys
raise SystemExit(0 if sys.version_info >= (3, 10) else 1)
PY
}

venv_is_stale() {
  [[ ! -f "${VENV_DIR}/pyvenv.cfg" ]] && return 0
  "${VENV_DIR}/bin/python" - <<'PY' >/dev/null 2>&1 && return 1 || return 0
import sys
raise SystemExit(0 if sys.version_info >= (3, 10) else 1)
PY
}

# ── Commands ───────────────────────────────────────────────────────────────────

audit() {
  info "Auditing workspace for promoted and quarantined asset classes"
  mkdir -p "${BUILD_DIR}"
  {
    echo "# RoyalUnifiedPlatform Workspace Audit"
    echo "# Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo ""
    echo "## Quarantine candidates (secrets, keys, DBs, logs, backups)"
    find "${ROOT_DIR}/.." -maxdepth 5 \
      \( -name '.env' -o -name '*.pem' -o -name '*.key' -o -name '*.db' \
         -o -name '*.sqlite' -o -name '*.log' -o -name '*backup*' \
         -o -name 'ssh.key' -o -name '*.gpg' \) \
      ! -path "${ROOT_DIR}/.venv/*" \
      ! -path "${ROOT_DIR}/build/*" \
      2>/dev/null || true
    echo ""
    echo "## Unsafe tooling found"
    find "${ROOT_DIR}/.." -maxdepth 5 \
      \( -name 'SecurityBypassTool.java' -o -name 'SimulatedGrayKey.py' \
         -o -name 'RealWebMimic*.java' -o -name 'real_web_mimic.py' \) \
      2>/dev/null || true
  } > "${BUILD_DIR}/quarantine-candidates.txt"
  ok "Audit written to build/quarantine-candidates.txt"
  wc -l "${BUILD_DIR}/quarantine-candidates.txt"
}

bootstrap() {
  ensure_python
  ensure_python_version
  info "Creating virtual environment and installing dependencies"
  if venv_is_stale; then
    info "Removing stale virtual environment"
    rm -rf "${VENV_DIR}"
  fi
  if [[ ! -f "${VENV_DIR}/pyvenv.cfg" ]]; then
    "${PYTHON_BIN}" -m venv "${VENV_DIR}"
    ok "Virtual environment created with $(${VENV_DIR}/bin/python --version)"
  fi
  "${VENV_DIR}/bin/python" -m pip install --upgrade pip --quiet
  grep -v '^# Copyright' "${ROOT_DIR}/services/api-gateway/requirements.txt" \
    | "${VENV_DIR}/bin/pip" install -r /dev/stdin --quiet
  ok "Dependencies installed"
}

build() {
  info "Validating source tree and compiling Python modules"
  [[ -f "${VENV_DIR}/bin/python" ]] || die "Run --bootstrap first"
  "${VENV_DIR}/bin/python" -m compileall \
    "${ROOT_DIR}/services/api-gateway/app" \
    "${ROOT_DIR}/tests" \
    -q
  ok "Python compilation successful"
  info "Running linter"
  "${VENV_DIR}/bin/ruff" check \
    "${ROOT_DIR}/services/api-gateway/app" \
    "${ROOT_DIR}/tests" \
    --quiet
  ok "Lint passed"
}

test_platform() {
  info "Running platform test suite (18 tests)"
  [[ -f "${VENV_DIR}/bin/pytest" ]] || die "Run --bootstrap first"
  mkdir -p "${BUILD_DIR}"
  "${VENV_DIR}/bin/pytest" -v "${ROOT_DIR}/tests"
  ok "All tests passed"
}

run_platform() {
  info "Starting API gateway on http://localhost:8000"
  info "API docs: http://localhost:8000/docs"
  info "Health:   http://localhost:8000/api/v1/health"
  info "Metrics:  http://localhost:8000/metrics"
  [[ -f "${VENV_DIR}/bin/uvicorn" ]] || die "Run --bootstrap first"
  cd "${ROOT_DIR}/services/api-gateway"
  exec "${ROOT_DIR}/.venv/bin/uvicorn" app.main:app \
    --host 0.0.0.0 \
    --port 8000 \
    --log-level info
}

package_platform() {
  info "Packaging clean product tree"
  mkdir -p "${DIST_DIR}"
  local pkg="${DIST_DIR}/RoyalUnifiedPlatform.tar.gz"
  tar \
    --exclude='.venv' \
    --exclude='build' \
    --exclude='dist' \
    --exclude='*.db' \
    --exclude='*.sqlite' \
    --exclude='*.log' \
    --exclude='__pycache__' \
    --exclude='.pytest_cache' \
    --exclude='node_modules' \
    --exclude='.DS_Store' \
    -czf "${pkg}" \
    -C "${ROOT_DIR}/.." \
    RoyalUnifiedPlatform
  ok "Package created: ${pkg}"
  ls -lh "${pkg}"
}

docker_stack() {
  command -v docker >/dev/null 2>&1 || die "docker is required for --docker"
  info "Building Docker images"
  docker compose -f "${ROOT_DIR}/docker-compose.yml" build
  ok "Docker images built"
}

clean() {
  info "Removing generated local artifacts"
  rm -rf "${BUILD_DIR}" "${DIST_DIR}" "${ROOT_DIR}/.pytest_cache"
  rm -f "${ROOT_DIR}/royal_unified_platform.db"
  rm -f "${ROOT_DIR}/services/api-gateway/royal_unified_platform.db"
  find "${ROOT_DIR}" -type f \( -name '*.db' -o -name '*.sqlite' -o -name '*.log' \) \
    ! -path "${ROOT_DIR}/.venv/*" -delete 2>/dev/null || true
  find "${ROOT_DIR}" -type d -name '__pycache__' \
    ! -path "${ROOT_DIR}/.venv/*" -prune -exec rm -rf {} + 2>/dev/null || true
  find "${ROOT_DIR}" -type d -name '.pytest_cache' -prune -exec rm -rf {} + 2>/dev/null || true
  ok "Clean complete"
}

verify() {
  info "Verifying required product files and health contracts"
  local required_files=(
    "README.md"
    "SECURITY.md"
    "PRODUCTION_READINESS.md"
    "PROJECT_AUDIT.md"
    "UNIFICATION_PLAN.md"
    "WWWW.md"
    "docker-compose.yml"
    ".env.example"
    ".dockerignore"
    "services/api-gateway/app/main.py"
    "services/api-gateway/app/security.py"
    "services/api-gateway/app/store.py"
    "services/api-gateway/app/billing.py"
    "services/api-gateway/app/engines.py"
    "services/api-gateway/app/config.py"
    "services/api-gateway/Dockerfile"
    "services/api-gateway/requirements.txt"
    "services/api-gateway/requirements-prod.txt"
    "apps/web-dashboard/index.html"
    "apps/web-dashboard/app.js"
    "apps/web-dashboard/styles.css"
    "apps/admin-console/index.html"
    "apps/admin-console/admin.js"
    "apps/desktop-client/index.html"
    "tests/test_platform.py"
    "tests/test_enhanced_platform.py"
    "docs/ARCHITECTURE.md"
    "docs/COMMERCIALIZATION.md"
    "docs/RUNBOOK.md"
    "docs/TROUBLESHOOTING.md"
    "infra/helm/royal-unified-platform/Chart.yaml"
    "infra/terraform/main.tf"
    ".github/workflows/ci.yml"
    "royal_platform_build.sh"
  )
  local missing=0
  for path in "${required_files[@]}"; do
    if [[ ! -f "${ROOT_DIR}/${path}" ]]; then
      echo "  MISSING: ${path}" >&2
      missing=$((missing + 1))
    fi
  done
  [[ ${missing} -eq 0 ]] || die "${missing} required file(s) missing"
  ok "All required files present"
  build
  test_platform
  ok "Verification complete"
}

security_scan() {
  info "Running local secret and dependency security checks"
  [[ -f "${VENV_DIR}/bin/bandit" ]] || die "Run --bootstrap first"

  info "Scanning for committed secret patterns"
  local secret_patterns='(BEGIN (RSA|OPENSSH|EC|DSA|PRIVATE) KEY|AKIA[0-9A-Z]{16}|password\s*=\s*["\x27][^"'\'']{8,}["\x27]|sk_live_[a-zA-Z0-9]{24,})'
  if grep -rInE "${secret_patterns}" \
    "${ROOT_DIR}" \
    --exclude-dir=.venv \
    --exclude-dir=build \
    --exclude-dir=dist \
    --exclude-dir=.pytest_cache \
    --exclude='*.md' \
    --exclude='*.example' \
    2>/dev/null; then
    die "Potential secret patterns found in platform source. Review and remove before committing."
  fi
  ok "No secret patterns found in platform source"

  info "Running bandit static analysis"
  "${VENV_DIR}/bin/bandit" \
    -q \
    -r "${ROOT_DIR}/services/api-gateway/app" \
    -ll \
    || die "Bandit found high-severity issues"
  ok "Bandit static analysis passed"

  info "Running pip-audit dependency scan"
  "${VENV_DIR}/bin/pip-audit" \
    -r <(grep -v '^# Copyright' "${ROOT_DIR}/services/api-gateway/requirements-prod.txt") \
    || info "pip-audit reported advisories — review before production release"
  ok "Security scan complete"
}

usage() {
  cat <<USAGE
${COPYRIGHT}

Usage: ./royal_platform_build.sh <command>

Commands:
  --audit          Scan workspace for quarantine candidates and unsafe tooling
  --bootstrap      Create virtual environment and install dependencies
  --build          Compile Python modules and run linter
  --test           Run the full test suite (18 tests)
  --run            Start the API gateway on http://localhost:8000
  --package        Create a clean distributable tar.gz package
  --docker         Build Docker images via Docker Compose
  --clean          Remove generated local artifacts (DBs, logs, caches)
  --verify         Verify all required files exist, then build and test
  --security-scan  Run secret scanning, bandit, and pip-audit

Environment:
  PYTHON_BIN       Python interpreter to use (default: python3.12 or python3)

Examples:
  chmod +x royal_platform_build.sh
  ./royal_platform_build.sh --bootstrap
  ./royal_platform_build.sh --build
  ./royal_platform_build.sh --test
  ./royal_platform_build.sh --run
  ./royal_platform_build.sh --verify
  ./royal_platform_build.sh --security-scan
  ./royal_platform_build.sh --package

USAGE
}

# ── Dispatch ───────────────────────────────────────────────────────────────────
[[ $# -eq 1 ]] || { usage; exit 2; }
case "$1" in
  --audit)         audit ;;
  --bootstrap)     bootstrap ;;
  --build)         build ;;
  --test)          test_platform ;;
  --run)           run_platform ;;
  --package)       package_platform ;;
  --docker)        docker_stack ;;
  --clean)         clean ;;
  --verify)        verify ;;
  --security-scan) security_scan ;;
  --help|-h)       usage ;;
  *) echo "Unknown command: $1" >&2; usage; exit 2 ;;
esac

# Copyright © 2026 Devin B. Royal. All Rights Reserved.
