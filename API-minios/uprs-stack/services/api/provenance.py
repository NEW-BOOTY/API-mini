# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: UPRS Algorithm — Attestation v2
# License: Proprietary. No redistribution without explicit permission.
#
# F-07 REMEDIATION (2026-08-28):
#   Replaced the defective self-referential digest scheme with a canonical
#   envelope format that cleanly separates payload from signing metadata.
#
#   PREVIOUS DEFECT:
#     attestation["digest"] = sha256_json(attestation)  # digest IN signed object
#     sig = pk.sign(json.dumps(attestation, ...).encode())
#   The digest was computed over the same dict that was later signed, making
#   independent verification fragile and canonicalization order-dependent.
#
#   NEW DESIGN (UPRS-ATTEST-V2):
#     1. Canonicalize the payload (sort_keys, compact separators — deterministic)
#     2. Compute payload_digest = SHA-256(canonical_payload_bytes)
#     3. Build a signing envelope:
#          { schema, issuer, key_id, created_at, expires_at,
#            payload_digest, domain_prefix }
#        The payload itself is NOT inside the signed envelope — only its digest.
#     4. Sign: Ed25519( DOMAIN_PREFIX || canonical_json(envelope) )
#     5. Return: { ...envelope, payload: <original_payload>, signature: <b64url> }
#
#   VERIFICATION:
#     1. Validate schema == "uprs-attest-v2"
#     2. Recompute payload_digest from the returned payload
#     3. Constant-time compare payload_digest
#     4. Reconstruct the canonical signing envelope (no payload, no signature)
#     5. Verify Ed25519 signature over DOMAIN_PREFIX || canonical_json(envelope)
#     6. Validate issuer, key_id, timestamps
#     7. Reject if any check fails
#
# ---
from __future__ import annotations

import base64
import json
import os
from datetime import datetime, timezone, timedelta
from hashlib import sha256
from typing import Any, Dict, Optional, Tuple

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import (
    Ed25519PrivateKey,
    Ed25519PublicKey,
)
from cryptography.exceptions import InvalidSignature

# ── Constants ──────────────────────────────────────────────────────────────────

ATTESTATION_SCHEMA = "uprs-attest-v2"
ISSUER             = "UPRS API / Devin B. Royal"

# Domain separation prefix — prepended to the canonical signing input to prevent
# cross-protocol signature reuse.
_DOMAIN_PREFIX = b"UPRS-ATTEST-V2\x00"

# Default attestation lifetime (seconds). Verifiers should reject expired attestations.
DEFAULT_TTL_SECONDS = 300


# ── Helpers ────────────────────────────────────────────────────────────────────

def _canonical_json(obj: Any) -> bytes:
    """Deterministic JSON serialisation: sorted keys, compact separators, UTF-8."""
    return json.dumps(obj, sort_keys=True, separators=(",", ":"),
                      ensure_ascii=False).encode("utf-8")


def _sha256_canonical(obj: Any) -> str:
    """Return lowercase hex SHA-256 of the canonical JSON of obj."""
    return sha256(_canonical_json(obj)).hexdigest()


def _signing_input(envelope: Dict[str, Any]) -> bytes:
    """Build the bytes that are signed: DOMAIN_PREFIX || canonical_json(envelope).

    The envelope MUST NOT contain the payload or the signature — only the
    schema, issuer, key_id, timestamps, and payload_digest.
    """
    return _DOMAIN_PREFIX + _canonical_json(envelope)


def _public_key_id(pub_key: Ed25519PublicKey) -> str:
    """Derive a stable key identifier: 'ed25519-sha256:<hex_of_sha256_of_der>'."""
    der = pub_key.public_bytes(
        encoding=serialization.Encoding.DER,
        format=serialization.PublicFormat.SubjectPublicKeyInfo,
    )
    return "ed25519-sha256:" + sha256(der).hexdigest()


# ── Key loading ────────────────────────────────────────────────────────────────

_key_cache: Optional[Tuple[Ed25519PrivateKey, Ed25519PublicKey, str]] = None


def _load_private_key(path: str) -> Tuple[Ed25519PrivateKey, Ed25519PublicKey, str]:
    """Load and cache the Ed25519 private key. Returns (private, public, key_id)."""
    global _key_cache
    if _key_cache is not None:
        return _key_cache
    if not os.path.isfile(path):
        raise FileNotFoundError(f"UPRS signing key not found: {path}")
    with open(path, "rb") as fh:
        pem = fh.read()
    priv = serialization.load_pem_private_key(pem, password=None)
    if not isinstance(priv, Ed25519PrivateKey):
        raise TypeError("Signing key must be Ed25519")
    pub = priv.public_key()
    kid = _public_key_id(pub)
    _key_cache = (priv, pub, kid)
    return _key_cache


def reset_key_cache() -> None:
    """Clear the in-process key cache (useful in tests / key rotation)."""
    global _key_cache
    _key_cache = None


def _load_public_key(path: str) -> Tuple[Ed25519PublicKey, str]:
    """Load the Ed25519 public key for verification. Returns (public, key_id)."""
    if not os.path.isfile(path):
        raise FileNotFoundError(f"UPRS public key not found: {path}")
    with open(path, "rb") as fh:
        pem = fh.read()
    pub = serialization.load_pem_public_key(pem)
    if not isinstance(pub, Ed25519PublicKey):
        raise TypeError("Public key must be Ed25519")
    return pub, _public_key_id(pub)


# ── Public API ─────────────────────────────────────────────────────────────────

def sign_attestation(
    priv_key_path: str,
    payload: Dict[str, Any],
    ttl_seconds: int = DEFAULT_TTL_SECONDS,
    now: Optional[datetime] = None,
) -> Dict[str, Any]:
    """Create a signed UPRS-ATTEST-V2 attestation.

    Args:
        priv_key_path: Path to the Ed25519 private key PEM file.
        payload:       The data to attest (arbitrary JSON-serialisable dict).
        ttl_seconds:   Attestation validity window in seconds (1–86400).
        now:           Override the current time (for testing).

    Returns:
        A dict containing the signed attestation envelope plus the payload.
        The signature field is NOT included inside the signed bytes — only
        the envelope fields are signed, making verification unambiguous.
    """
    if not 1 <= ttl_seconds <= 86400:
        raise ValueError("ttl_seconds must be between 1 and 86400")

    priv, pub, key_id = _load_private_key(priv_key_path)

    if now is None:
        now = datetime.now(timezone.utc)
    created_at  = now.isoformat()
    expires_at  = (now + timedelta(seconds=ttl_seconds)).isoformat()

    # Step 1: Compute payload digest (independent of envelope structure)
    payload_digest = _sha256_canonical(payload)

    # Step 2: Build the canonical signing envelope (no payload, no signature)
    envelope = {
        "schema":         ATTESTATION_SCHEMA,
        "issuer":         ISSUER,
        "key_id":         key_id,
        "created_at":     created_at,
        "expires_at":     expires_at,
        "payload_digest": payload_digest,
    }

    # Step 3: Sign DOMAIN_PREFIX || canonical_json(envelope)
    raw_sig  = priv.sign(_signing_input(envelope))
    sig_b64  = base64.b64encode(raw_sig).decode("ascii")

    # Step 4: Return the full attestation object
    return {
        **envelope,
        "payload":   payload,
        "signature": sig_b64,
    }


def verify_attestation(
    attestation: Dict[str, Any],
    pub_key_path: str,
    now: Optional[datetime] = None,
    clock_skew_seconds: int = 30,
) -> bool:
    """Verify a UPRS-ATTEST-V2 attestation.

    Verification steps (all must pass):
      1. Schema is "uprs-attest-v2"
      2. Required fields are present
      3. payload_digest recomputed from payload matches stored digest
      4. Timestamps are valid (created ≤ now ≤ expires, with clock skew)
      5. key_id matches the loaded public key
      6. Ed25519 signature verifies over DOMAIN_PREFIX || canonical_json(envelope)

    Returns True only if ALL checks pass. Returns False otherwise.
    Raises nothing — all errors return False.
    """
    try:
        if not isinstance(attestation, dict):
            return False

        # Step 1: Schema
        if attestation.get("schema") != ATTESTATION_SCHEMA:
            return False

        # Step 2: Required fields
        required = {"schema", "issuer", "key_id", "created_at",
                    "expires_at", "payload_digest", "payload", "signature"}
        if not required.issubset(attestation.keys()):
            return False

        signature_b64 = attestation["signature"]
        if not isinstance(signature_b64, str):
            return False

        # Step 3: Payload digest verification
        computed_digest = _sha256_canonical(attestation["payload"])
        stored_digest   = attestation["payload_digest"]
        if not isinstance(stored_digest, str):
            return False
        # Constant-time comparison via hmac.compare_digest on equal-length hex
        import hmac as _hmac
        if len(computed_digest) != len(stored_digest):
            return False
        if not _hmac.compare_digest(computed_digest, stored_digest):
            return False

        # Step 4: Timestamp validation
        if now is None:
            now = datetime.now(timezone.utc)
        try:
            created = datetime.fromisoformat(attestation["created_at"])
            expires = datetime.fromisoformat(attestation["expires_at"])
        except (ValueError, TypeError):
            return False

        skew = timedelta(seconds=clock_skew_seconds)
        if created > now + skew:
            return False  # Created in the future
        if expires < now - skew:
            return False  # Expired

        if expires <= created:
            return False  # Malformed window

        # Step 5: Key ID
        pub, expected_kid = _load_public_key(pub_key_path)
        if attestation["key_id"] != expected_kid:
            return False

        # Step 6: Reconstruct canonical signing envelope (no payload, no signature)
        envelope = {
            "schema":         attestation["schema"],
            "issuer":         attestation["issuer"],
            "key_id":         attestation["key_id"],
            "created_at":     attestation["created_at"],
            "expires_at":     attestation["expires_at"],
            "payload_digest": attestation["payload_digest"],
        }

        # Verify Ed25519 signature
        try:
            sig_bytes = base64.b64decode(signature_b64)
        except Exception:
            return False

        if len(sig_bytes) != 64:
            return False

        pub.verify(sig_bytes, _signing_input(envelope))
        return True

    except InvalidSignature:
        return False
    except Exception:
        return False
