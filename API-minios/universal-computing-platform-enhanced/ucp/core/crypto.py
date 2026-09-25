# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Signing with honest capability reporting.
If `cryptography` is installed: real Ed25519 signatures, keypair persisted
locally under data/keys/. Otherwise: a hash-based fallback that is clearly
labeled simulated=True and MUST NOT be presented as a cryptographic signature.
"""
import os

try:
    from cryptography.hazmat.primitives.asymmetric.ed25519 import (
        Ed25519PrivateKey,
    )
    from cryptography.hazmat.primitives import serialization

    HAVE_CRYPTOGRAPHY = True
except ImportError:
    HAVE_CRYPTOGRAPHY = False

KEY_DIR = os.path.join("data", "keys")
PRIV_PATH = os.path.join(KEY_DIR, "ed25519_private.pem")
PUB_PATH = os.path.join(KEY_DIR, "ed25519_public.pem")
_PRIVATE_KEY_MODE = 0o600
_PUBLIC_KEY_MODE = 0o644


def _chmod_best_effort(path, mode):
    try:
        os.chmod(path, mode)
    except OSError:
        # Some filesystems do not support POSIX modes. Signature generation must
        # continue, but the receipt still records the signature method honestly.
        pass


def _load_or_create_keypair():
    os.makedirs(KEY_DIR, mode=0o700, exist_ok=True)
    _chmod_best_effort(KEY_DIR, 0o700)
    if os.path.exists(PRIV_PATH):
        _chmod_best_effort(PRIV_PATH, _PRIVATE_KEY_MODE)
        with open(PRIV_PATH, "rb") as f:
            private_key = serialization.load_pem_private_key(f.read(), password=None)
    else:
        private_key = Ed25519PrivateKey.generate()
        private_bytes = private_key.private_bytes(
            encoding=serialization.Encoding.PEM,
            format=serialization.PrivateFormat.PKCS8,
            encryption_algorithm=serialization.NoEncryption(),
        )
        fd = os.open(PRIV_PATH, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, _PRIVATE_KEY_MODE)
        with os.fdopen(fd, "wb") as f:
            f.write(private_bytes)
        _chmod_best_effort(PRIV_PATH, _PRIVATE_KEY_MODE)
        with open(PUB_PATH, "wb") as f:
            f.write(
                private_key.public_key().public_bytes(
                    encoding=serialization.Encoding.PEM,
                    format=serialization.PublicFormat.SubjectPublicKeyInfo,
                )
            )
        _chmod_best_effort(PUB_PATH, _PUBLIC_KEY_MODE)
    return private_key


def sign_bytes(data: bytes):
    """Returns (signature_hex, method). method is 'ed25519' or 'hash_only_simulated'."""
    if HAVE_CRYPTOGRAPHY:
        private_key = _load_or_create_keypair()
        sig = private_key.sign(data)
        return sig.hex(), "ed25519"
    else:
        import hashlib

        # Explicitly NOT a signature: a labeled fallback so downstream code
        # and reports can distinguish real crypto from local-only hashing.
        return hashlib.sha256(b"simulated-signature:" + data).hexdigest(), "hash_only_simulated"
