#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ ! -f "$ROOT/dist/phcsystem.jar" ]]; then
  "$ROOT/build.sh"
fi
exec java -jar "$ROOT/dist/phcsystem.jar" "$@"
# Copyright © 2026, Devin B. Royal. All rights reserved.
