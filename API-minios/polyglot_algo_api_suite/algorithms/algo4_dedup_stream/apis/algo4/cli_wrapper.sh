#!/usr/bin/env bash
# Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
source ../../config/license.env
KEY_ARG="${1:-}"
shift || true
if [[ ",${LICENSE_KEY}," != *",${KEY_ARG},"* ]]; then
  echo '{"error":"Invalid or missing LICENSE_KEY"}' >&2
  exit 401
fi
cd ../../algorithms/algo4_dedup_stream
exec cargo run --release --quiet
# End of file. © 2026 Devin B. Royal. All rights reserved.
