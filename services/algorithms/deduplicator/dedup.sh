#!/bin/bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

set -euo pipefail

input=$(cat)
echo "$input" | jq -c '.items | group_by(.key) | map({key: .[0].key, value: .[0].value, count: length, conflict: (length > 1)})' | jq '{deduplicated: ., summary: {unique: length, conflicts: (map(select(.conflict)) | length)}}'
End of file. © 2026 Devin B. Royal. All rights reserved.
