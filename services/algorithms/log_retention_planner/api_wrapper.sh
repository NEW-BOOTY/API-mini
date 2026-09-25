#!/bin/bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

set -euo pipefail

LICENSE_FILE="${SUITE_ROOT:-.}/config/license.key"
LICENSE_KEY="${LICENSE_KEY:-}"

if [ -z "$LICENSE_KEY" ]; then
    echo '{"error":"Missing LICENSE_KEY"}' >&2
    exit 1
fi

if ! grep -qxF "$LICENSE_KEY" "$LICENSE_FILE" 2>/dev/null; then
    echo '{"error":"Invalid license key"}' >&2
    exit 1
fi

exec "$(dirname "$0")/retention_planner.sh"
# End of file. © 2026 Devin B. Royal. All rights reserved.
