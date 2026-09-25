<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Installation

## Requirements
- Python 3.11+
- `git`, `make`, `sqlite3`, `openssl`, `curl`, `jq` (checked by `ucp doctor`;
  the CLI itself does not require all of these, `ucp doctor` reports which
  are actually missing on your machine rather than assuming)
- Optional: Node.js 20+ (only needed if you extend `web/` with a real
  TypeScript build step later — the shipped dashboard runs as plain JS
  with no build)
- Optional: `cryptography` Python package, for real Ed25519 signing
  (`pip install cryptography` or `pip install -e .[crypto]`)
- Optional: `fastapi` + `uvicorn`, for the API server
  (`pip install fastapi uvicorn`)
- Optional: `pytest`, to run the test suite (`pip install -e .[dev]`)

## Steps
```bash
git clone <repo-url> universal-computing-platform
cd universal-computing-platform
bash scripts/install.sh
source .venv/bin/activate
ucp doctor
ucp prove-all
```

`scripts/install.sh` verifies your Python/Node versions, creates a venv,
installs the package in editable mode with dev+crypto extras, runs
`ucp doctor`, runs the test suite, and runs `ucp prove-all` — and reports
honestly (non-zero exit) if any step fails, rather than continuing past a
failure.

## Verifying your install worked
```bash
ucp simulate examples/hospital.reality.json --steps 100
cat reports/reality_simulation_report.json
```
If this produces a report with `"status": "pass"` and a
`receipts/reality_simulation_receipt.json` file, your install is correct.
