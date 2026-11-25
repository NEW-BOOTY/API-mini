#!/usr/bin/env python3
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# Royalty Specification SDK (Python) demonstration — run by the control panel as
# a subprocess with PYTHONPATH pointed at services/royalty_sdk/python.
#
# Prints exactly ONE JSON line on stdout (the last line) so the panel can parse it.
# Takes NO user input.
# =============================================================================
import json
import os
import sys

ROOT = "/Volumes/INTELLECTUAL-PROPERTY/API-mini"
sys.path.insert(0, os.path.join(ROOT, "services", "royalty_sdk", "python"))
ROYALTY_YAML = os.path.join(ROOT, "royalty.yaml")

from java1kind_royalty import Sovereign, generate_zk_proof
from java1kind_royalty import crypto
from java1kind_royalty.crypto import (
    derive_key, encrypt_field, decrypt_field, kem_keygen, kem_encapsulate,
    kem_decapsulate, verify_zk_proof,
)


def main():
    out = {"copyright": "Copyright © Devin B. Royal. All Rights Reserved."}
    # ── Sovereign: enforce() ──────────────────────────────────────────────────
    # Use ROYALTY_SECRET from env (set by panel.py) for the demo.
    import time as _time
    secret = os.environ.get("ROYALTY_SECRET", "panel-demo-sovereign-secret-32-bytes!")
    sov = Sovereign(ROYALTY_YAML, secret=secret)
    # Generate a valid ZK-proof token so enforce() shows an authenticated result
    zk_token = sov.generate_zk_proof("demo-operator")
    ctx = {
        "path": "/patients/1",
        "method": "GET",
        "headers": {"x-royalty-proof": zk_token, "x-consent": "granted", "x-tenant": "demo"},
        "timestamp": int(_time.time() * 1000),
        "ip": "127.0.0.1",
        "user_agent": "JAVA1KIND-Demo/1.0",
        "body": b"",
        "query": {},
    }
    res = sov.enforce(ctx)
    out["enforce"] = {
        "allowed": res.allowed,
        "duration_ms": res.duration_ms,
        "auth_method": res.auth.method,
        "auth_authenticated": res.auth.authenticated,
        "trust_score": res.trust.score,
        "trust_decision": res.trust.decision,
        "policy_allowed": res.policy.allowed,
        "error": res.error,
    }

    # ── Sovereign: protect() — PII encryption ─────────────────────────────────
    # protect_response encrypts top-level string fields named in `fields`.
    record = {"name": "Ada Lovelace", "diagnosis": "influenza", "ssn": "123-45-6789"}
    protected = sov.protect(record, ["diagnosis", "ssn"])
    diagnosis_val = protected.get("diagnosis")
    ssn_val = protected.get("ssn")
    diagnosis_encrypted = isinstance(diagnosis_val, dict)
    ssn_encrypted = isinstance(ssn_val, dict)
    out["protect"] = {
        "input": record,
        "protected_fields": ["diagnosis", "ssn"],
        "diagnosis_transformed": diagnosis_encrypted,
        "ssn_transformed": ssn_encrypted,
        "name_preserved": protected.get("name") == "Ada Lovelace",
        "diagnosis_alg": (diagnosis_val or {}).get("alg") if diagnosis_encrypted else None,
        "diagnosis_ciphertext_len": len((diagnosis_val or {}).get("ciphertext", "")) if diagnosis_encrypted else 0,
        "ssn_ciphertext_len": len((ssn_val or {}).get("ciphertext", "")) if ssn_encrypted else 0,
    }

    # ── Sovereign: verify_chain() — Merkle-DAG integrity ───────────────────────
    out["verify_chain"] = sov.verify_chain()

    # ── Sovereign: generate_zk_proof() ────────────────────────────────────────
    token = sov.generate_zk_proof("customer-42")
    out["zk_proof"] = {"token_len": len(token), "token_prefix": token[:48]}

    # ── AES encryption round-trip ──────────────────────────────────────────────
    key = derive_key("panel-demo-secret")
    field = encrypt_field("highly-confidential-payload-12345", key)
    rt = decrypt_field(field, key)
    out["aes"] = {"alg": field["alg"], "roundtrip_ok": rt == "highly-confidential-payload-12345",
                  "iv_len": len(field["iv"]), "tag_len": len(field["tag"])}

    # ── KEM key agreement ──────────────────────────────────────────────────────
    pub, priv = kem_keygen()
    ss1, ct = kem_encapsulate(pub)
    ss2 = kem_decapsulate(priv, ct)
    out["kem"] = {"scheme": "kyber-1024-simulation", "shared_secret_match": ss1 == ss2,
                  "secret_len": len(ss1)}

    # ── ZK proof verify (good key vs bad key) ───────────────────────────────────
    zt = generate_zk_proof("royalty-secret", "identity-1")
    out["zk_verify"] = {"good_key_valid": verify_zk_proof("royalty-secret", zt),
                        "bad_key_valid": verify_zk_proof("wrong-secret", zt)}

    # ── Status summary ─────────────────────────────────────────────────────────
    out["status"] = sov.status()

    sys.stdout.write(json.dumps(out, default=str) + "\n")


if __name__ == "__main__":
    main()

# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
