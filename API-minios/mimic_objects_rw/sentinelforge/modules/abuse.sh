# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

#!/bin/bash
source .env
mkdir -p raw_data/abuse

log_info "Testing Rate Limit Bypasses..."
for i in {1..50}; do
    curl -s -o /dev/null -w "%{http_code}" "$TARGET_URL" &
done
wait
log_info "Rapid fire test completed. Checking for 429 responses..."

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
