# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Attestation: a signed statement about a trust evaluation."""
from ..core.crypto import sign_bytes
from ..core.hashing import canonical_json_bytes


def attest(trust_result):
    sig, method = sign_bytes(canonical_json_bytes(trust_result))
    return {"attests_to": trust_result, "signature": sig, "signature_method": method}
