#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Ed25519/cosign-style detached signing helper.
# =============================================================================

from __future__ import annotations

import base64
import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

COPYRIGHT_TEXT = "Copyright © Devin B. Royal. All Rights Reserved."


def run(command: list[str], input_data: bytes | None = None) -> bytes:
    proc = subprocess.run(command, input=input_data, capture_output=True, check=True)
    return proc.stdout


def sign(artifact: Path, private_key: Path) -> dict:
    digest = hashlib.sha256(artifact.read_bytes()).hexdigest()
    signature = artifact.with_suffix(artifact.suffix + ".sig")
    run(["openssl", "pkeyutl", "-sign", "-inkey", str(private_key), "-rawin", "-in", str(artifact), "-out", str(signature)])
    payload = {"artifact": str(artifact), "signature": str(signature), "sha256": digest, "algorithm": "Ed25519", "copyright": COPYRIGHT_TEXT}
    artifact.with_suffix(artifact.suffix + ".sig.json").write_text(json.dumps(payload, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return payload


def verify(artifact: Path, signature: Path, public_key: Path) -> dict:
    proc = subprocess.run(["openssl", "pkeyutl", "-verify", "-pubin", "-inkey", str(public_key), "-rawin", "-in", str(artifact), "-sigfile", str(signature)], capture_output=True)
    return {"artifact": str(artifact), "signature": str(signature), "public_key": str(public_key), "status": "valid" if proc.returncode == 0 else "invalid", "sha256": hashlib.sha256(artifact.read_bytes()).hexdigest(), "copyright": COPYRIGHT_TEXT}


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("usage: ed25519_sign.py sign ARTIFACT PRIVATE_KEY | verify ARTIFACT SIGNATURE PUBLIC_KEY", file=sys.stderr)
        return 2
    if argv[0] == "sign":
        print(json.dumps(sign(Path(argv[1]), Path(argv[2])), indent=2, sort_keys=True))
        return 0
    if argv[0] == "verify":
        print(json.dumps(verify(Path(argv[1]), Path(argv[2]), Path(argv[3])), indent=2, sort_keys=True))
        return 0
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
