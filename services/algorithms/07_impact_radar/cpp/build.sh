#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v g++ >/dev/null 2>&1; then
  echo "g++ is required to build ImpactRadar." >&2
  exit 127
fi
mkdir -p build ../../../bin
g++ -std=c++17 -O2 -Wall -Wextra -pedantic impact_radar.cpp -o build/impact_radar
cp build/impact_radar ../../../bin/impact-radar
echo "Built ImpactRadar at bin/impact-radar"
# End of file. © 2026 Devin B. Royal. All rights reserved.
