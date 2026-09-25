#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 is required to run AlgorithmWeaver." >&2
  exit 127
fi
python3 algorithm_weaver.py "$@"
# End of file. © 2026 Devin B. Royal. All rights reserved.
