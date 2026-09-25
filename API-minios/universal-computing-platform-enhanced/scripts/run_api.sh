#!/usr/bin/env bash
# Copyright (c) 2026, Devin B. Royal. All rights reserved.
set -euo pipefail
python3 -c "from ucp.api.server import HAVE_FASTAPI; import sys; sys.exit(0 if HAVE_FASTAPI else 1)" || {
  echo "[run_api] fastapi/uvicorn not installed. Run: pip install fastapi uvicorn" >&2
  exit 2
}
ucp api
