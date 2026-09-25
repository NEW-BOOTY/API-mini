#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.
set -euo pipefail
cd "$(dirname "$0")"
if command -v cargo >/dev/null 2>&1; then
  cargo run --quiet -- "$@"
elif command -v rustc >/dev/null 2>&1; then
  mkdir -p target/manual
  rustc src/main.rs -O -o target/manual/genesis_mind
  ./target/manual/genesis_mind "$@"
else
  echo "Cargo or rustc is required to run GenesisMind." >&2
  exit 127
fi
# End of file. © 2026 Devin B. Royal. All rights reserved.
