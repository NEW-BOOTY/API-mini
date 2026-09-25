# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

#!/bin/bash
source .env
mkdir -p raw_data/diff_matrix

log_info "Executing Triple-Token Differential Analysis..."

# 1. Map Admin State
curl -H "$AUTH_TOKEN_ADMIN" "$TARGET_API_BASE/map" > raw_data/diff_matrix/admin_map.json

# 2. Replay as User & Guest
for token in "$AUTH_TOKEN_USER" "None"; do
    log_info "Testing access for Identity: $token"
    # Logic to replay admin_map.json paths with $token
    # Compare HTTP status codes and body lengths
done

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
