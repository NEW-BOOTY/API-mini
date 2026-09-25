# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

#!/bin/bash
source .env
mkdir -p raw_data/web

log "Scanning with Nuclei..."
if ! command -v nuclei &> /dev/null; then
    go install -v github.com/projectdiscovery/nuclei/v2/cmd/nuclei@latest
fi
nuclei -u "$TARGET_URL" -severity critical,high,medium -json -o raw_data/web/nuclei.json

if [ "$ENABLE_DOCKER_ZAP" = true ]; then
    log "Running ZAP Baseline via Docker..."
    docker run --rm -v $(pwd):/zap/wrk/:rw owasp/zap2docker-stable zap-baseline.py         -t "$TARGET_URL" -g gen.conf -J zap_report.json
    mv zap_report.json raw_data/web/
fi

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
