"""
Copyright © 2025 Devin B. Royal. All Rights Reserved.

Royal Platform — Python CryptoService
Cross-language implementation of the Royal crypto envelope format.

Implements the same envelope format as RoyalCryptoService.java:
  {"v": 2, "alg": "AES-256-GCM+AURA7", "kid": "...", "iv": "...", "tag": "...", "ct": "..."}

Dependencies:
  pip install cryptography==43.0.1

Usage:
    from royal_crypto.crypto_service import CryptoService, KeyBundle

    keys = KeyBundle.generate("key-2026-01")
    envelope = CryptoService.encrypt(b"hello world", keys)
    plaintext = CryptoService.decrypt_auto(envelope, keys)
    keys.clear()
"""
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import os
import secrets
from dataclasses import dataclass
from enum import Enum
from typing import Any

from cryptography.hazmat.primitives.ciphers.aead import AESGCM, ChaCha20Poly1305
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from cryptography.hazmat.backends import default_backend


# ── Constants ─────────────────────────────────────────────────────────────────
AES_KEY_BYTES     = 32
AES_IV_BYTES      = 12
AURA7_KEY_BYTES   = 32
AURA7_NONCE_BYTES = 16
CHACHA_KEY_BYTES  = 32
CHACHA_IV_BYTES   = 12
ENVELOPE_VERSION  = 2
LEGACY_VERSION    = 1


# ── Aura-7 Python implementation ──────────────────────────────────────────────
class Aura7Engine:
    """
    Python port of Aura-7 v2 stream cipher.
    Must produce identical output to the Java reference implementation.
    """

    ROUND_CONSTANTS = [
        0x6A09E667F3BCC908, 0xBB67AE8584CAA73B,
        0x3C6EF372FE94F82B, 0xA54FF53A5F1D36F1,
        0x510E527FADE682D1, 0x9B05688C2B3E6C1F,
        0x1F83D9ABFB41BD6B, 0x5BE0CD19137E2179,
    ]
    STATE_WORDS  = 8
    FOLD_ROUNDS  = 20
    MASK64       = 0xFFFFFFFFFFFFFFFF

    def __init__(self, key: bytes, nonce: bytes):
        if len(key) != AURA7_KEY_BYTES:
            raise ValueError(f"Aura-7 requires 32-byte key, got {len(key)}")
        if len(nonce) != AURA7_NONCE_BYTES:
            raise ValueError(f"Aura-7 requires 16-byte nonce, got {len(nonce)}")

        derived = self._hkdf_derive(key, nonce, "aura7-v2-subkey", AURA7_KEY_BYTES)
        self._state = [0] * self.STATE_WORDS
        self._counter = 0
        self._cleared = False
        self._init_state(derived, nonce)

    def _hkdf_derive(self, ikm: bytes, salt: bytes, info: str, length: int) -> bytes:
        hkdf = HKDF(
            algorithm=hashes.SHA256(),
            length=length,
            salt=salt if salt else bytes(32),
            info=info.encode(),
            backend=default_backend(),
        )
        return hkdf.derive(ikm)

    def _init_state(self, key32: bytes, nonce: bytes) -> None:
        import struct
        kw = struct.unpack_from("<4Q", key32)
        nw = struct.unpack_from("<2Q", nonce)
        rc = self.ROUND_CONSTANTS
        M  = self.MASK64

        self._state[0] = (kw[0] ^ rc[0]) & M
        self._state[1] = (kw[1] ^ rc[1]) & M
        self._state[2] = (kw[2] ^ rc[2]) & M
        self._state[3] = (kw[3] ^ rc[3]) & M
        self._state[4] = (nw[0] ^ rc[4]) & M
        self._state[5] = (nw[1] ^ rc[5]) & M
        self._state[6] = (self._state[0] ^ self._state[4] ^ rc[6]) & M
        self._state[7] = (self._state[1] ^ self._state[5] ^ rc[7]) & M

        for _ in range(self.FOLD_ROUNDS):
            self._fold()
        self._counter = 0

    def _rotl64(self, x: int, n: int) -> int:
        return ((x << n) | (x >> (64 - n))) & self.MASK64

    def _rotr64(self, x: int, n: int) -> int:
        return ((x >> n) | (x << (64 - n))) & self.MASK64

    def _fold(self) -> None:
        s  = self._state
        rc = self.ROUND_CONSTANTS
        M  = self.MASK64
        N  = self.STATE_WORDS

        # Forward pass
        for i in range(N):
            nxt = (i + 1) % N
            prv = (i + N - 1) % N
            s[i] = (self._rotl64(s[i], 17) ^ ((s[nxt] + rc[i]) & M) + self._rotr64(s[prv], 13)) & M

        # Backward pass
        for i in range(N - 1, -1, -1):
            nxt = (i + 1) % N
            s[i] = (s[i] ^ (self._rotl64(s[nxt], 31) + self._counter) & M) & M

        self._counter = (self._counter + 1) & M

    def _keystream_byte(self, position: int) -> int:
        word_idx = position % self.STATE_WORDS
        byte_idx = (position // self.STATE_WORDS) % 8
        ks = (self._state[word_idx] >> (byte_idx * 8)) & 0xFF
        self._fold()
        return ks

    def process(self, data: bytes) -> bytes:
        if self._cleared:
            raise RuntimeError("Aura7Engine has been cleared and cannot be reused.")
        return bytes(b ^ self._keystream_byte(i) for i, b in enumerate(data))

    def generate_keystream(self, length: int) -> bytes:
        if self._cleared:
            raise RuntimeError("Aura7Engine has been cleared.")
        return bytes(self._keystream_byte(i) for i in range(length))

    def clear(self) -> None:
        for i in range(self.STATE_WORDS):
            self._state[i] = 0
        self._counter = 0
        self._cleared = True

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.clear()

    @staticmethod
    def generate_nonce() -> bytes:
        return secrets.token_bytes(AURA7_NONCE_BYTES)

    @staticmethod
    def generate_key() -> bytes:
        return secrets.token_bytes(AURA7_KEY_BYTES)


# ── Key bundle ────────────────────────────────────────────────────────────────
@dataclass
class KeyBundle:
    kid:      str
    aes_key:  bytes
    aura7_key: bytes

    def clear(self) -> None:
        # Zero key material (best-effort in Python — GC may retain copies)
        if self.aes_key:
            bytearray(self.aes_key)[:] = b'\x00' * len(self.aes_key)
        if self.aura7_key:
            bytearray(self.aura7_key)[:] = b'\x00' * len(self.aura7_key)

    @classmethod
    def generate(cls, kid: str) -> "KeyBundle":
        return cls(
            kid=kid,
            aes_key=secrets.token_bytes(AES_KEY_BYTES),
            aura7_key=Aura7Engine.generate_key(),
        )

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.clear()


# ── Encryption modes ──────────────────────────────────────────────────────────
class Mode(Enum):
    AES_GCM_ONLY  = "AES-256-GCM"
    CHACHA20_ONLY = "CHACHA20-POLY1305"
    AES_GCM_AURA7 = "AES-256-GCM+AURA7"   # DEFAULT
    AURA7_AES_GCM = "AURA7+AES-256-GCM"


# ── CryptoService ─────────────────────────────────────────────────────────────
class CryptoService:
    """
    Unified cryptographic service for Python platform services.
    Implements the Royal Platform crypto envelope format (v=2).
    """

    # ── Public API ─────────────────────────────────────────────────────────────

    @classmethod
    def encrypt(cls, plaintext: bytes, keys: KeyBundle, mode: Mode = Mode.AES_GCM_AURA7) -> str:
        """Encrypt plaintext and return a JSON envelope string."""
        return {
            Mode.AES_GCM_ONLY:  cls._encrypt_aes_gcm,
            Mode.CHACHA20_ONLY: cls._encrypt_chacha20,
            Mode.AES_GCM_AURA7: cls._encrypt_aes_gcm_aura7,
            Mode.AURA7_AES_GCM: cls._encrypt_aura7_aes_gcm,
        }[mode](plaintext, keys)

    @classmethod
    def decrypt_auto(cls, envelope: str, keys: KeyBundle) -> bytes:
        """Decrypt any envelope version. Dispatches by 'v' field."""
        node = json.loads(envelope)
        v = node["v"]
        if v == LEGACY_VERSION:
            return cls._decrypt_legacy_v1(node, keys)
        if v == ENVELOPE_VERSION:
            return cls._decrypt_v2(node, keys)
        raise ValueError(f"Unknown envelope version: {v}")

    @classmethod
    def decrypt(cls, envelope: str, keys: KeyBundle) -> bytes:
        """Decrypt a v=2 envelope. Raises if version != 2."""
        node = json.loads(envelope)
        if node["v"] != ENVELOPE_VERSION:
            raise ValueError(f"Expected v=2, got v={node['v']}. Use decrypt_auto().")
        return cls._decrypt_v2(node, keys)

    @classmethod
    def migrate_v1_to_v2(cls, v1_envelope: str, keys: KeyBundle) -> str:
        """Decrypt a v=1 envelope and re-encrypt as v=2."""
        plaintext = cls.decrypt_auto(v1_envelope, keys)
        return cls.encrypt(plaintext, keys, Mode.AES_GCM_AURA7)

    # ── AES-256-GCM ────────────────────────────────────────────────────────────

    @classmethod
    def _encrypt_aes_gcm(cls, plaintext: bytes, keys: KeyBundle) -> str:
        iv  = secrets.token_bytes(AES_IV_BYTES)
        aes = AESGCM(keys.aes_key)
        ct_tag = aes.encrypt(iv, plaintext, None)
        ct, tag = ct_tag[:-16], ct_tag[-16:]
        return cls._build_envelope(Mode.AES_GCM_ONLY.value, keys.kid, iv, tag, ct)

    @classmethod
    def _decrypt_aes_gcm(cls, node: dict, keys: KeyBundle) -> bytes:
        iv  = _b64d(node["iv"])
        tag = _b64d(node["tag"])
        ct  = _b64d(node["ct"])
        aes = AESGCM(keys.aes_key)
        return aes.decrypt(iv, ct + tag, None)

    # ── ChaCha20-Poly1305 ──────────────────────────────────────────────────────

    @classmethod
    def _encrypt_chacha20(cls, plaintext: bytes, keys: KeyBundle) -> str:
        iv  = secrets.token_bytes(CHACHA_IV_BYTES)
        cc  = ChaCha20Poly1305(keys.aes_key)
        ct_tag = cc.encrypt(iv, plaintext, None)
        ct, tag = ct_tag[:-16], ct_tag[-16:]
        return cls._build_envelope(Mode.CHACHA20_ONLY.value, keys.kid, iv, tag, ct)

    @classmethod
    def _decrypt_chacha20(cls, node: dict, keys: KeyBundle) -> bytes:
        iv  = _b64d(node["iv"])
        tag = _b64d(node["tag"])
        ct  = _b64d(node["ct"])
        cc  = ChaCha20Poly1305(keys.aes_key)
        return cc.decrypt(iv, ct + tag, None)

    # ── AES-GCM(inner) + Aura-7(outer) ────────────────────────────────────────

    @classmethod
    def _encrypt_aes_gcm_aura7(cls, plaintext: bytes, keys: KeyBundle) -> str:
        # Step 1: AES-256-GCM inner
        aes_iv = secrets.token_bytes(AES_IV_BYTES)
        aes    = AESGCM(keys.aes_key)
        ct_tag = aes.encrypt(aes_iv, plaintext, None)
        aes_ct, aes_tag = ct_tag[:-16], ct_tag[-16:]

        # Step 2: Aura-7 outer over (aes_iv || aes_ct || aes_tag)
        inner_payload = aes_iv + aes_ct + aes_tag
        aura7_nonce   = Aura7Engine.generate_nonce()
        with Aura7Engine(keys.aura7_key, aura7_nonce) as engine:
            aura7_ct = engine.process(inner_payload)

        return cls._build_envelope(Mode.AES_GCM_AURA7.value, keys.kid, aura7_nonce, aes_tag, aura7_ct)

    @classmethod
    def _decrypt_aes_gcm_aura7(cls, node: dict, keys: KeyBundle) -> bytes:
        aura7_nonce = _b64d(node["iv"])
        aes_tag     = _b64d(node["tag"])
        aura7_ct    = _b64d(node["ct"])

        # Step 1: Aura-7 outer decryption
        with Aura7Engine(keys.aura7_key, aura7_nonce) as engine:
            inner_payload = engine.process(aura7_ct)

        # Step 2: Extract AES-GCM components
        aes_iv  = inner_payload[:AES_IV_BYTES]
        aes_ct  = inner_payload[AES_IV_BYTES:-16]
        tag_from_payload = inner_payload[-16:]

        # Verify tag consistency (constant-time)
        if not hmac.compare_digest(aes_tag, tag_from_payload):
            raise ValueError("AEAD tag mismatch — ciphertext may be tampered.")

        # Step 3: AES-256-GCM inner decryption (AEAD tag verified here)
        aes = AESGCM(keys.aes_key)
        return aes.decrypt(aes_iv, aes_ct + aes_tag, None)

    # ── Aura-7(inner) + AES-GCM(outer) ────────────────────────────────────────

    @classmethod
    def _encrypt_aura7_aes_gcm(cls, plaintext: bytes, keys: KeyBundle) -> str:
        # Step 1: Aura-7 inner
        aura7_nonce = Aura7Engine.generate_nonce()
        with Aura7Engine(keys.aura7_key, aura7_nonce) as engine:
            aura7_ct = engine.process(plaintext)

        # Step 2: AES-256-GCM outer over (aura7_nonce || aura7_ct)
        inner_payload = aura7_nonce + aura7_ct
        aes_iv = secrets.token_bytes(AES_IV_BYTES)
        aes    = AESGCM(keys.aes_key)
        ct_tag = aes.encrypt(aes_iv, inner_payload, None)
        aes_ct, aes_tag = ct_tag[:-16], ct_tag[-16:]

        return cls._build_envelope(Mode.AURA7_AES_GCM.value, keys.kid, aes_iv, aes_tag, aes_ct)

    @classmethod
    def _decrypt_aura7_aes_gcm(cls, node: dict, keys: KeyBundle) -> bytes:
        aes_iv  = _b64d(node["iv"])
        aes_tag = _b64d(node["tag"])
        aes_ct  = _b64d(node["ct"])

        # Step 1: AES-256-GCM outer (AEAD tag verified — fail fast)
        aes = AESGCM(keys.aes_key)
        inner_payload = aes.decrypt(aes_iv, aes_ct + aes_tag, None)

        # Step 2: Aura-7 inner decryption
        aura7_nonce = inner_payload[:AURA7_NONCE_BYTES]
        aura7_ct    = inner_payload[AURA7_NONCE_BYTES:]
        with Aura7Engine(keys.aura7_key, aura7_nonce) as engine:
            return engine.process(aura7_ct)

    # ── V2 dispatch ────────────────────────────────────────────────────────────

    @classmethod
    def _decrypt_v2(cls, node: dict, keys: KeyBundle) -> bytes:
        alg = node["alg"]
        dispatch = {
            "AES-256-GCM":       cls._decrypt_aes_gcm,
            "CHACHA20-POLY1305": cls._decrypt_chacha20,
            "AES-256-GCM+AURA7": cls._decrypt_aes_gcm_aura7,
            "AURA7+AES-256-GCM": cls._decrypt_aura7_aes_gcm,
        }
        if alg not in dispatch:
            raise ValueError(f"Unknown algorithm: {alg}")
        return dispatch[alg](node, keys)

    # ── Legacy v=1 ─────────────────────────────────────────────────────────────

    @classmethod
    def _decrypt_legacy_v1(cls, node: dict, keys: KeyBundle) -> bytes:
        nonce = _b64d(node["iv"])
        ct    = _b64d(node["ct"])
        with Aura7Engine(keys.aura7_key, nonce) as engine:
            return engine.process(ct)

    # ── Envelope builder ───────────────────────────────────────────────────────

    @staticmethod
    def _build_envelope(alg: str, kid: str, iv: bytes, tag: bytes, ct: bytes) -> str:
        return json.dumps({
            "v":   ENVELOPE_VERSION,
            "alg": alg,
            "kid": kid,
            "iv":  _b64e(iv),
            "tag": _b64e(tag),
            "ct":  _b64e(ct),
        }, separators=(",", ":"))


# ── Helpers ───────────────────────────────────────────────────────────────────
def _b64e(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()

def _b64d(s: str) -> bytes:
    pad = 4 - len(s) % 4
    if pad != 4:
        s += "=" * pad
    return base64.urlsafe_b64decode(s)


# Copyright © 2025 Devin B. Royal. All Rights Reserved.
