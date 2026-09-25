#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Secret manager abstraction for SPOS.
# =============================================================================

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."


def load_secret(name: str) -> str:
    backend = os.getenv("SECRET_BACKEND", "env")
    if backend == "env":
        value = os.getenv(name, "")
        if not value:
            raise RuntimeError(f"missing runtime secret: {name}")
        return value
    if backend == "vault":
        path = os.getenv("VAULT_SECRET_PATH", "secret/data/spos")
        proc = subprocess.run(["vault", "kv", "get", "-format=json", path], text=True, capture_output=True, check=True)
        payload = json.loads(proc.stdout)
        return payload["data"]["data"][name]
    if backend == "sops":
        file_path = Path(os.environ["SOPS_SECRETS_FILE"])
        proc = subprocess.run(["sops", "-d", str(file_path)], text=True, capture_output=True, check=True)
        payload = json.loads(proc.stdout)
        return payload[name]
    if backend == "aws-secrets-manager":
        secret_id = os.getenv("AWS_SECRET_ID", "/spos/production/runtime")
        proc = subprocess.run(["aws", "secretsmanager", "get-secret-value", "--secret-id", secret_id, "--query", "SecretString", "--output", "text"], text=True, capture_output=True, check=True)
        payload = json.loads(proc.stdout)
        return payload[name]
    raise RuntimeError(f"unsupported SECRET_BACKEND: {backend}")


EXAMPLE_BACKENDS = {
    "vault": {"SECRET_BACKEND": "vault", "VAULT_ADDR": "https://vault.example.com", "VAULT_SECRET_PATH": "secret/data/spos"},
    "aws": {"SECRET_BACKEND": "aws-secrets-manager", "AWS_SECRET_ID": "/spos/production/runtime"},
    "sops": {"SECRET_BACKEND": "sops", "SOPS_SECRETS_FILE": "secrets.enc.json"},
}

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
