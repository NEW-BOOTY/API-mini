# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Receipt generation: every proof-bearing command writes one of these."""
import time
import uuid
from .hashing import sha256_hex, canonical_json_bytes
from .crypto import sign_bytes
from .filesystem import write_json_atomic


def write_receipt(path, command, report):
    body_hash = sha256_hex(report)
    signature, method = sign_bytes(canonical_json_bytes(report))
    receipt = {
        "receipt_id": str(uuid.uuid4()),
        "command": command,
        "timestamp_unix": time.time(),
        "report_sha256": body_hash,
        "signature": signature,
        "signature_method": method,
        "simulated_signature": method != "ed25519",
    }
    write_json_atomic(path, receipt)
    return receipt
