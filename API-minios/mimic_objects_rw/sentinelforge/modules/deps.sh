# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

#!/bin/bash
source .env
mkdir -p reports/deps raw_data/deps

log_info "Running Trivy FS Scan..."
if ! command -v trivy &> /dev/null; then
    wget -qO - https://aquasecurity.github.io/trivy-repo/dabest.gpg | sudo apt-key add -
    echo "deb https://aquasecurity.github.io/trivy-repo/deb $(lsb_release -sc) main" | sudo tee -a /etc/apt/sources.list.d/trivy.list
    sudo apt-get update && sudo apt-get install -y trivy
fi

trivy fs . --format json --output raw_data/deps/trivy_results.json --severity CRITICAL,HIGH

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
