""" 
Copyright © 2024 Devin B. Royal.
All Rights reserved.
"""
# ThreatSuite — lightweight wrapper & runtime

This repository contains a collection of threat-detection scripts and models under `threatsuite/`.  
The `app/` folder provides a production-ready FastAPI wrapper that can list and invoke detector modules safely.

## Quickstart

1. Create a virtualenv and install deps:
```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

2. Run locally:
```bash
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

3. List available detectors:
```
GET /detectors
```

4. Run a detector:
```
POST /run
{
  "module": "threatsuite.models.nlp.phish_classifier",
  "function": "run",
  "params": {"text": "example@example.com"}
}
```

## Security
- A basic `security/scan_secrets.py` script is provided to search for likely secrets in repository files.
- CI includes `bandit` and `pytest` steps.

## Notes
- Many detector modules may require model weights or external resources. Provide those files under `threatsuite/` or modify modules to download them at runtime.
