#!/usr/bin/env bash
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
echo "============================================================"
echo "/* Copyright © 2025 Devin B. Royal. All Rights Reserved. */"
echo "============================================================"
set -euo pipefail

python3 -m venv .venv || true
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
uvicorn app.main:app --host 127.0.0.1 --port 8000 --reload
