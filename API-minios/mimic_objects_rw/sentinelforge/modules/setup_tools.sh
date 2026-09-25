# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */
#!/bin/bash
echo "🔧 Installing required security tools..."
export PATH="$PATH:$HOME/go/bin:/usr/local/bin"

# Install Go if missing
command -v go >/dev/null 2>&1 || { echo "Go not found. Please install Go first."; exit 1; }

# Nuclei
command -v nuclei >/dev/null 2>&1 || go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest

# Gitleaks
command -v gitleaks >/dev/null 2>&1 || go install github.com/gitleaks/gitleaks/v8@latest

# Trivy
command -v trivy >/dev/null 2>&1 || curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin

echo "✅ Tools ready."
