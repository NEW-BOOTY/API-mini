#!/bin/bash
# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

set -e

PROJECT_NAME="sentinelforge"
INSTALL_DIR="$HOME/$PROJECT_NAME"
COPYRIGHT_HEADER="# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */"

echo "=== SentinelForge Build Script v2.2 ==="

# Check if project exists
if [ -d "$INSTALL_DIR" ]; then
    echo "⚠️  Project already exists at $INSTALL_DIR"
    read -p "Overwrite? (y/N): " choice
    case "$choice" in
        y|Y ) rm -rf "$INSTALL_DIR" ;;
        * ) echo "Exiting."; exit 0 ;;
    esac
fi

mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR"

echo "📁 Setting up project structure..."

mkdir -p config modules tools reports evidence templates logs

# ====================== CONFIG ======================
cat > config/default.env << EOL
$COPYRIGHT_HEADER

TARGET_URL="https://example.com"
NOTIFY_SLACK_WEBHOOK=""
MAX_CONCURRENCY=6
TIMEOUT_MINUTES=90
EOL

# ====================== MAIN ORCHESTRATOR ======================
cat > main.sh << 'EOF'
#!/bin/bash
'"$COPYRIGHT_HEADER"'
source config/default.env 2>/dev/null || true

echo -e "\033[0;36m🚀 SentinelForge v2.2 - External Security Review Orchestrator\033[0m"
echo "Copyright © Devin B. Royal. All Rights Reserved."

START_TIME=$(date +%s)
REPORT_DIR="reports/$(date +%Y%m%d_%H%M%S)"
LOG_FILE="logs/audit_$(date +%Y%m%d_%H%M%S).log"

mkdir -p "$REPORT_DIR" logs

log() { echo "[$(date '+%H:%M:%S')] $1" | tee -a "$LOG_FILE"; }

log "Starting audit for $TARGET_URL"

# Ensure tools are available
export PATH="$PATH:$HOME/go/bin:/usr/local/bin"

./modules/setup_tools.sh
./modules/depscan.sh
./modules/secretscan.sh
./modules/webscan.sh
./modules/authreview.sh
./modules/tenant_isolation.sh
./modules/abuse_rate.sh
./modules/backup_restore.sh
./modules/report.sh "$REPORT_DIR"

END_TIME=$(date +%s)
log "✅ Audit completed in $((END_TIME-START_TIME)) seconds. Report → $REPORT_DIR"
EOF
chmod +x main.sh

# ====================== TOOL SETUP ======================
cat > modules/setup_tools.sh << EOF
$COPYRIGHT_HEADER
#!/bin/bash
echo "🔧 Installing required security tools..."
export PATH="\$PATH:\$HOME/go/bin:/usr/local/bin"

# Install Go if missing
command -v go >/dev/null 2>&1 || { echo "Go not found. Please install Go first."; exit 1; }

# Nuclei
command -v nuclei >/dev/null 2>&1 || go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest

# Gitleaks
command -v gitleaks >/dev/null 2>&1 || go install github.com/gitleaks/gitleaks/v8@latest

# Trivy
command -v trivy >/dev/null 2>&1 || curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin

echo "✅ Tools ready."
EOF
chmod +x modules/setup_tools.sh

# ====================== MODULES ======================
echo "Creating all security modules..."

modules_list=("depscan" "secretscan" "webscan" "authreview" "tenant_isolation" "abuse_rate" "backup_restore" "report")

for mod in "${modules_list[@]}"; do
cat > "modules/${mod}.sh" << EOF
$COPYRIGHT_HEADER
#!/bin/bash
echo "🔬 Running ${mod^} module..."

case "$mod" in
    depscan)
        command -v trivy >/dev/null 2>&1 && trivy fs . --format table --exit-code 0 || echo "Trivy not available"
        ;;
    secretscan)
        command -v gitleaks >/dev/null 2>&1 && gitleaks detect --source . --report-format json --report-path "\$REPORT_DIR/secrets.json" || true
        ;;
    webscan)
        command -v nuclei >/dev/null 2>&1 && nuclei -u "\$TARGET_URL" -severity critical,high -o "\$REPORT_DIR/nuclei.txt" || echo "Nuclei scan skipped"
        ;;
    *)
        echo "Module ${mod} - ready for your custom tests (ffuf, curl, etc.)"
        ;;
esac

echo "✅ ${mod^} module completed."
EOF
chmod +x "modules/${mod}.sh"
done

# ====================== DOCKER & README ======================
cat > Dockerfile << EOD
$COPYRIGHT_HEADER
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y curl git golang-go wget unzip
WORKDIR /app
COPY . .
CMD ["./main.sh"]
EOD

cat > docker-compose.yml << EOC
$COPYRIGHT_HEADER
version: '3.8'
services:
  sentinelforge:
    build: .
    volumes:
      - ./reports:/app/reports
      - ./logs:/app/logs
    environment:
      - TARGET_URL=\${TARGET_URL}
EOC

cat > README.md << EOR
$COPYRIGHT_HEADER

# SentinelForge v2.2
Copyright © Devin B. Royal. All Rights Reserved.

Run with: ./main.sh
EOR

echo ""
echo "🎉 SentinelForge v2.2 Built Successfully at: $INSTALL_DIR"
echo ""
echo "Next Steps:"
echo "   cd $INSTALL_DIR"
echo "   cp config/default.env .env && nano .env"
echo "   ./main.sh"
echo ""