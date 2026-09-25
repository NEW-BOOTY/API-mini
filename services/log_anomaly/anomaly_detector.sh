# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

#!/bin/bash
# Intelligent log anomaly clustering using keyword frequency and simple grouping

set -euo pipefail

ANOMALY_KEYWORDS="error|fail|critical|exception|timeout|connection refused|segfault"
CLUSTER_THRESHOLD=${CLUSTER_THRESHOLD:-3}

cluster_logs() {
    local log_file="$1"
    if [ ! -f "$log_file" ]; then
        echo "Error: Log file not found: $log_file"
        return 1
    fi
    
    echo "=== Log Anomaly Report ==="
    echo "File: $log_file"
    echo "Timestamp: $(date)"
    echo "------------------------"
    
    # Extract potential anomalies
    grep -E -i "$ANOMALY_KEYWORDS" "$log_file" | head -50 | while read -r line; do
        echo "[ANOMALY] $line"
    done
    
    # Simple clustering by error type
    echo -e "\n=== Clusters ==="
    grep -E -i "$ANOMALY_KEYWORDS" "$log_file" | sed 's/.*\(error\|fail\|critical\|exception\).*/\1/' | \
        sort | uniq -c | sort -nr | head -10 | while read -r count type; do
        if [ "$count" -ge "$CLUSTER_THRESHOLD" ]; then
            echo "Cluster '$type': $count occurrences"
        fi
    done
}

if [ $# -eq 0 ]; then
    echo "Usage: $0 <logfile>"
    echo "Example: $0 /var/log/syslog"
    exit 1
fi

cluster_logs "$1"
# End of file. © 2026 Devin B. Royal. All rights reserved.
