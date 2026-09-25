# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

#!/bin/bash
source .env
log_info "Securing Evidence Vault..."

# Capture Screenshots via Playwright
node lib/stealth_fuzz.js --screenshot

# Package & Encrypt
zip -r evidence_raw.zip raw_data/ reports/
# Simple AES-256 encryption with a key from .env
openssl enc -aes-256-cbc -salt -pbkdf2 -iter 210000 -in evidence_raw.zip -out reports/final/evidence_vault.enc -k "$VAULT_PASSWORD"
rm evidence_raw.zip
log_info "Evidence Vault Finalized: reports/final/evidence_vault.enc"

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
