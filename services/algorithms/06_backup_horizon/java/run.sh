#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.
set -euo pipefail
cd "$(dirname "$0")"
if [ ! -d build/classes ]; then
  ./build.sh >/dev/null
fi
java -cp build/classes com.royal.backup.BackupHorizon "$@"
# End of file. © 2026 Devin B. Royal. All rights reserved.
