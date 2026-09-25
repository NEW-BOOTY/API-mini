#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.
set -euo pipefail
cd "$(dirname "$0")"
if command -v go >/dev/null 2>&1; then
  go run ./cmd/priority_compass "$@"
else
  echo "Go is required to run PriorityCompass from source." >&2
  exit 127
fi
# End of file. © 2026 Devin B. Royal. All rights reserved.
