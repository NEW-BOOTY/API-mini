#!/bin/bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

# This script reads a JSON array of log entries via stdin and outputs a retention plan.
# Input format: [{"path":"...", "size_mb":..., "age_days":..., "importance":"high|medium|low"}, ...]
# Requires: jq

set -euo pipefail

jq -c '.[]' | while IFS= read -r line; do
    path=$(echo "$line" | jq -r '.path')
    size=$(echo "$line" | jq -r '.size_mb')
    age=$(echo "$line" | jq -r '.age_days')
    importance=$(echo "$line" | jq -r '.importance')

    action="keep"
    reason="within limits"

    if [ "$age" -gt 90 ]; then
        action="delete"
        reason="older than 90 days"
    elif [ "$size" -gt 500 ] && [ "$importance" == "low" ]; then
        action="compress"
        reason="large size and low importance"
    elif [ "$age" -gt 30 ] && [ "$importance" != "high" ]; then
        action="compress"
        reason="moderate age, non-high importance"
    fi

    echo "{ \"path\": \"$path\", \"action\": \"$action\", \"reason\": \"$reason\" }"
done | jq -s '.'
# End of file. © 2026 Devin B. Royal. All rights reserved.
