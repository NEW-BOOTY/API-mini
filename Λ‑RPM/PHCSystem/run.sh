#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f "$ROOT/dist/phcsystem.jar" ]] || "$ROOT/build.sh"
exec java -jar "$ROOT/dist/phcsystem.jar" "$@"
# Copyright © 2026, Devin B. Royal. All rights reserved.
