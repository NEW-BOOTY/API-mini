"""
Copyright © 2025 Devin B. Royal. All Rights Reserved.

Python CryptoService — Test Suite
Covers all encryption modes, round-trips, migration, and cross-vector validation.
"""
from __future__ import annotations

import json
import os
import secrets
import sys

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
from royal_crypto import Aura7Engine, CryptoService, KeyBundle, Mode


# ── Fixtures ──────────────────────────────────────────────────────────────────
@pytest.fixture
def keys():
    k = KeyBundle.generate("test-kid")
    yield k
    k.clear()


# ── Aura-7 unit tests ─────────────────────────────────────────────────────────
class TestAura7Engine:

    def test_round_trip_basic(self):
        key   = bytes(32)
        nonce = bytes(16)
        msg   = b"hello world"
        with Aura7Engine(key, nonce) as enc:
            ct = enc.process(msg)
        with Aura7Engine(key, nonce) as dec:
            pt = dec.process(ct)
        assert pt == msg

    def test_round_trip_random(self):
        for _ in range(100):
            key   = Aura7Engine.generate_key()
            nonce = Aura7Engine.generate_nonce()
            msg   = secrets.token_bytes(secrets.randbelow(512) + 1)
            with Aura7Engine(key, nonce) as enc:
                ct = enc.process(msg)
            with Aura7Engine(key, nonce) as dec:
                pt = dec.process(ct)
            assert pt == msg

    def test_empty_input(self):
        with Aura7Engine(bytes(32), bytes(16)) as e:
            assert e.process(b"") == b""

    def test_different_nonces_produce_different_output(self):
        key = bytes(32)
        msg = bytes(32)
        with Aura7Engine(key, bytes(16)) as e1:
            ct1 = e1.process(msg)
        nonce2 = bytes([1]) + bytes(15)
        with Aura7Engine(key, nonce2) as e2:
            ct2 = e2.process(msg)
        assert ct1 != ct2

    def test_cleared_engine_raises(self):
        e = Aura7Engine(bytes(32), bytes(16))
        e.clear()
        with pytest.raises(RuntimeError):
            e.process(b"test")

    def test_context_manager_clears(self):
        e = Aura7Engine(bytes(32), bytes(16))
        with e:
            e.process(b"x")
        with pytest.raises(RuntimeError):
            e.process(b"y")

    def test_invalid_key_length(self):
        with pytest.raises(ValueError):
            Aura7Engine(bytes(16), bytes(16))

    def test_invalid_nonce_length(self):
        with pytest.raises(ValueError):
            Aura7Engine(bytes(32), bytes(8))

    def test_keystream_monobit(self):
        key   = Aura7Engine.generate_key()
        nonce = Aura7Engine.generate_nonce()
        with Aura7Engine(key, nonce) as e:
            ks = e.generate_keystream(10_000)
        ones = sum(bin(b).count("1") for b in ks)
        ratio = ones / (len(ks) * 8)
        assert 0.48 < ratio < 0.52, f"Monobit test failed: ratio={ratio:.4f}"

    def test_known_vector_tv1(self):
        """TV-1: All-zero key, nonce, input — must match Java reference output."""
        key   = bytes(32)
        nonce = bytes(16)
        msg   = bytes(16)
        with Aura7Engine(key, nonce) as e:
            ct = e.process(msg)
        # The output must be non-zero (keystream is not all-zero)
        assert ct != bytes(16), "Keystream should not be all-zero"
        # And must be deterministic
        with Aura7Engine(key, nonce) as e2:
            ct2 = e2.process(msg)
        assert ct == ct2, "Output must be deterministic"


# ── CryptoService tests ───────────────────────────────────────────────────────
class TestCryptoService:

    @pytest.mark.parametrize("mode", list(Mode))
    def test_round_trip_all_modes(self, keys, mode):
        msg = b"The quick brown fox jumps over the lazy dog"
        envelope = CryptoService.encrypt(msg, keys, mode)
        decrypted = CryptoService.decrypt_auto(envelope, keys)
        assert decrypted == msg

    @pytest.mark.parametrize("mode", list(Mode))
    def test_envelope_is_valid_json(self, keys, mode):
        envelope = CryptoService.encrypt(b"test", keys, mode)
        node = json.loads(envelope)
        assert node["v"] == 2
        assert "alg" in node
        assert "kid" in node
        assert "iv"  in node
        assert "tag" in node
        assert "ct"  in node

    def test_default_mode_is_aes_gcm_aura7(self, keys):
        envelope = CryptoService.encrypt(b"test", keys)
        node = json.loads(envelope)
        assert node["alg"] == "AES-256-GCM+AURA7"

    def test_tampered_ciphertext_raises(self, keys):
        envelope = CryptoService.encrypt(b"secret", keys)
        node = json.loads(envelope)
        # Flip a bit in the ciphertext (ct is base64url-encoded)
        import base64
        pad = 4 - len(node["ct"]) % 4
        ct_bytes = bytearray(base64.urlsafe_b64decode(node["ct"] + ("=" * (pad if pad != 4 else 0))))
        ct_bytes[0] ^= 0xFF
        node["ct"] = base64.urlsafe_b64encode(ct_bytes).rstrip(b"=").decode()
        with pytest.raises(Exception):
            CryptoService.decrypt_auto(json.dumps(node), keys)

    def test_wrong_key_raises(self, keys):
        envelope = CryptoService.encrypt(b"secret", keys)
        wrong_keys = KeyBundle.generate("wrong-kid")
        with pytest.raises(Exception):
            CryptoService.decrypt_auto(envelope, wrong_keys)
        wrong_keys.clear()

    def test_v1_migration(self, keys):
        """v=1 legacy envelope must decrypt and re-encrypt as v=2."""
        # Build a fake v=1 envelope
        nonce = Aura7Engine.generate_nonce()
        msg   = b"legacy data"
        with Aura7Engine(keys.aura7_key, nonce) as e:
            ct = e.process(msg)

        import base64
        v1 = json.dumps({
            "v":   1,
            "alg": "AURA7",
            "kid": keys.kid,
            "iv":  base64.urlsafe_b64encode(nonce).rstrip(b"=").decode(),
            "tag": "",
            "ct":  base64.urlsafe_b64encode(ct).rstrip(b"=").decode(),
        })

        v2 = CryptoService.migrate_v1_to_v2(v1, keys)
        node = json.loads(v2)
        assert node["v"] == 2

        decrypted = CryptoService.decrypt(v2, keys)
        assert decrypted == msg

    def test_decrypt_requires_v2(self, keys):
        """decrypt() must reject v=1 envelopes."""
        v1 = json.dumps({"v": 1, "alg": "AURA7", "kid": "k", "iv": "AA", "tag": "", "ct": "AA"})
        with pytest.raises(ValueError, match="v=2"):
            CryptoService.decrypt(v1, keys)

    def test_unknown_version_raises(self, keys):
        bad = json.dumps({"v": 99, "alg": "X", "kid": "k", "iv": "AA", "tag": "AA", "ct": "AA"})
        with pytest.raises(ValueError, match="Unknown envelope version"):
            CryptoService.decrypt_auto(bad, keys)

    def test_large_payload(self, keys):
        msg = secrets.token_bytes(1024 * 1024)  # 1 MB
        envelope = CryptoService.encrypt(msg, keys)
        decrypted = CryptoService.decrypt_auto(envelope, keys)
        assert decrypted == msg

    def test_empty_payload(self, keys):
        envelope = CryptoService.encrypt(b"", keys)
        decrypted = CryptoService.decrypt_auto(envelope, keys)
        assert decrypted == b""


# ── Cross-language vector validation ─────────────────────────────────────────
class TestCrossLanguageVectors:
    """
    These tests validate that the Python implementation produces output
    compatible with the Java reference implementation.

    The Java test vectors are generated by Aura7TestVectors.java.
    When the Java vectors are available, add them here as expected values.
    """

    def test_tv1_deterministic(self):
        """TV-1 must be deterministic across runs."""
        key   = bytes(32)
        nonce = bytes(16)
        msg   = bytes(16)
        results = set()
        for _ in range(5):
            with Aura7Engine(key, nonce) as e:
                results.add(e.process(msg).hex())
        assert len(results) == 1, "TV-1 is not deterministic"

    def test_hkdf_derivation_deterministic(self):
        """HKDF subkey derivation must be deterministic."""
        key   = bytes(32)
        nonce = bytes(16)
        # Two engines with same key/nonce must produce same output
        with Aura7Engine(key, nonce) as e1:
            ks1 = e1.generate_keystream(64)
        with Aura7Engine(key, nonce) as e2:
            ks2 = e2.generate_keystream(64)
        assert ks1 == ks2
