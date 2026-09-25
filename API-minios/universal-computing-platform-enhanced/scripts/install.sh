#!/usr/bin/env bash
# Copyright (c) 2026, Devin B. Royal. All rights reserved.
set -euo pipefail

REQUIRED_PYTHON_MAJOR=3
REQUIRED_PYTHON_MINOR=11

echo "[install] checking Python version..."
PY_VERSION=$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
PY_MAJOR=$(echo "$PY_VERSION" | cut -d. -f1)
PY_MINOR=$(echo "$PY_VERSION" | cut -d. -f2)
if [ "$PY_MAJOR" -lt "$REQUIRED_PYTHON_MAJOR" ] || { [ "$PY_MAJOR" -eq "$REQUIRED_PYTHON_MAJOR" ] && [ "$PY_MINOR" -lt "$REQUIRED_PYTHON_MINOR" ]; }; then
  echo "[install] FAIL: Python >= 3.11 required, found $PY_VERSION" >&2
  exit 1
fi
echo "[install] Python $PY_VERSION OK"

if command -v node >/dev/null 2>&1; then
  echo "[install] Node found: $(node --version) (optional, only needed for a future web/ build step)"
else
  echo "[install] Node not found (optional, dashboard runs without it)"
fi

echo "[install] creating virtual environment..."
python3 -m venv .venv
# shellcheck disable=SC1091
source .venv/bin/activate

echo "[install] installing package (editable, dev+crypto extras)..."
pip install --upgrade pip
pip install -e ".[dev,crypto]"

echo "[install] running ucp doctor..."
ucp doctor || { echo "[install] doctor reported missing required tools — see output above"; }

echo "[install] running test suite..."
pytest -q

echo "[install] running full proof harness..."
ucp prove-all

echo "[install] DONE. Activate with: source .venv/bin/activate"
