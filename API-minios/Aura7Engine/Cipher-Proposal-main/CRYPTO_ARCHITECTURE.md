# Royal Platform — Cryptographic Architecture

**Copyright © 2025 Devin B. Royal. All Rights Reserved.**
**Version:** 2.0 | **Date:** April 2026

---

## 1. Overview

The Royal Platform uses a layered cryptographic architecture with three tiers:

```
┌─────────────────────────────────────────────────────────────┐
│  Tier 1: Standard AEAD (AES-256-GCM or ChaCha20-Poly1305)  │
│  Provides: IND-CCA2 security, authentication, peer review   │
├─────────────────────────────────────────────────────────────┤
│  Tier 2: Aura-7 Stream Cipher (proprietary, defense-depth)  │
│  Provides: Additional obfuscation layer, forward secrecy    │
├─────────────────────────────────────────────────────────────┤
│  Tier 3: Key Management (HKDF-SHA256, rotation, KMS)        │
│  Provides: Key derivation, rotation, separation of duties   │
└─────────────────────────────────────────────────────────────┘
```

**Security guarantee:** AES-256-GCM alone provides IND-CCA2 security.
Aura-7 is defense-in-depth — if AES-GCM is somehow broken, Aura-7 adds
an additional layer. If Aura-7 is broken, AES-GCM still protects the data.

---

## 2. Aura-7 v2 Specification

### 2.1 Parameters

| Parameter | Value | Notes |
|-----------|-------|-------|
| State size | 512 bits (8 × 64-bit words) | |
| Key size | 256 bits (32 bytes) | Required |
| Wide-key mode | 512 bits (64 bytes) | Optional |
| Nonce size | 128 bits (16 bytes) | Required, unique per (key, message) |
| Fold rounds (init) | 20 | Increased from 16 for security margin |
| Fold rounds (stream) | 1 per byte | |
| Subkey derivation | HKDF-SHA256 | Master key → per-message key |

### 2.2 Round Constants

Derived from fractional parts of sqrt(2), sqrt(3), sqrt(5), sqrt(7), sqrt(11),
sqrt(13), sqrt(17), sqrt(19) — nothing-up-my-sleeve construction.

### 2.3 fold() Permutation

```
Forward pass (i = 0..7):
  state[i] = rotl64(state[i], 17)
           ^ (state[(i+1)%8] + ROUND_CONSTANTS[i])
           + rotr64(state[(i-1+8)%8], 13)

Backward pass (i = 7..0):
  state[i] ^= (rotl64(state[(i+1)%8], 31) + counter) & MASK64

counter++
```

All operations are fixed-cost arithmetic — no data-dependent branches,
no table lookups. Constant-time by construction.

### 2.4 HKDF-SHA256 Subkey Derivation

```
PRK = HMAC-SHA256(salt=nonce, IKM=master_key)
K   = HMAC-SHA256(PRK, info="aura7-v2-subkey" || 0x01)[0:32]
```

This ensures that even if the master key is reused across contexts,
each derived subkey is cryptographically independent.

### 2.5 Security Properties

- **Keystream independence:** Different nonces produce independent keystreams
- **Forward secrecy:** Counter prevents keystream reuse within a session
- **Memory hygiene:** `clear()` zeroes all state after use
- **Misuse resistance:** Cleared engines throw `IllegalStateException`

### 2.6 Known Limitations

- Not peer-reviewed by the cryptographic community
- No formal security proof (IND-CPA, IND-CCA2)
- **Must be wrapped in AES-256-GCM for production use**

---

## 3. Crypto Envelope Format

### 3.1 v=2 Envelope (current)

```json
{
  "v":   2,
  "alg": "AES-256-GCM+AURA7",
  "kid": "key-2026-01",
  "iv":  "<base64url, 16 bytes>",
  "tag": "<base64url, 16 bytes>",
  "ct":  "<base64url, variable>"
}
```

### 3.2 Algorithm Values

| `alg` | Description | Use case |
|-------|-------------|----------|
| `AES-256-GCM` | AES-256-GCM only | Standard, fastest |
| `CHACHA20-POLY1305` | ChaCha20-Poly1305 only | No AES-NI hardware |
| `AES-256-GCM+AURA7` | AES-GCM inner, Aura-7 outer | **Default** |
| `AURA7+AES-256-GCM` | Aura-7 inner, AES-GCM outer | Alternative layering |

### 3.3 v=1 Envelope (legacy — migrate immediately)

```json
{
  "v":   1,
  "alg": "AURA7",
  "kid": "old-key",
  "iv":  "<base64url, 16 bytes>",
  "tag": "",
  "ct":  "<base64url>"
}
```

v=1 envelopes have **no authentication**. They must be migrated to v=2
using `RoyalCryptoService.migrateV1ToV2()` or `CryptoService.migrate_v1_to_v2()`.

### 3.4 Layered Encryption Detail

**AES-256-GCM+AURA7 (default):**
```
Encrypt:
  1. aes_iv  = random(12 bytes)
  2. (aes_ct, aes_tag) = AES-256-GCM.encrypt(plaintext, aes_iv)
  3. inner   = aes_iv || aes_ct || aes_tag
  4. a7_nonce = random(16 bytes)
  5. ct      = Aura7.encrypt(inner, a7_nonce)
  6. envelope = {iv: a7_nonce, tag: aes_tag, ct: ct}

Decrypt:
  1. inner   = Aura7.decrypt(ct, a7_nonce)
  2. Verify: aes_tag == inner[-16:]  (constant-time)
  3. plaintext = AES-256-GCM.decrypt(inner[12:-16], aes_iv, aes_tag)
```

Note: AEAD tag is verified **before** Aura-7 decryption in the
`AURA7+AES-256-GCM` mode (AES-GCM outer decrypts first, verifying the tag).

---

## 4. Key Management

### 4.1 Key Types

| Key | Size | Algorithm | Purpose |
|-----|------|-----------|---------|
| AES key | 256 bits | AES-256-GCM | Primary AEAD encryption |
| Aura-7 key | 256 bits | Aura-7 v2 | Secondary stream cipher |
| Ed25519 private | 256 bits | EdDSA | JWT signing, attestations |
| HMAC key | 256 bits | HMAC-SHA256 | Evidence bundle integrity |
| TOTP secret | 160 bits | TOTP/HOTP | MFA |

### 4.2 Key Derivation

All per-message keys are derived via HKDF-SHA256:
```
subkey = HKDF-SHA256(IKM=master_key, salt=nonce, info=context_string, L=32)
```

Context strings:
- `"aura7-v2-subkey"` — Aura-7 per-message key
- `"skrp-aes-v2"` — SKRP rotation AES key
- `"skrp-aura7-v2"` — SKRP rotation Aura-7 key

### 4.3 Key IDs (kid)

Every key bundle has a `kid` (key ID) that is included in every envelope.
This enables:
- Key rotation without re-encrypting all data immediately
- Audit trail of which key encrypted which data
- Gradual migration to new keys

Format: `"key-YYYY-MM"` (e.g., `"key-2026-04"`)

### 4.4 Key Rotation (SKRP v2)

Session Key Re-Folding Protocol:
1. After N packets (default: 10,000), generate 32-byte random salt
2. Derive next keys: `K_next = HKDF(K_curr, salt, context, 32)`
3. Zero old key material
4. Increment key version

### 4.5 Key Storage

| Environment | Storage |
|-------------|---------|
| Development | `.env` file (never commit) |
| CI | GitHub Actions secrets |
| Production | AWS Secrets Manager / HashiCorp Vault |

---

## 5. Service Crypto Profiles

### 5.1 AXIOM Token Service
- JWT signing: **Ed25519** (EdDSA)
- JWT verification: Ed25519, RS256, ES256 (multi-algorithm JWKS)
- Internal token exchange: Ed25519 (ephemeral keypair in emulator)

### 5.2 SovereignGuard
- Evidence bundles: **HMAC-SHA256** with dedicated `EVIDENCE_HMAC_KEY`
- Dual-hash chain: SHA-256 + SHA-512 over findings
- Optional S3 archival: server-side AES-256

### 5.3 UPRS / Governance
- Attestation signing: **Ed25519**
- Content hashing: SHA-256 + SHA-512 dual-hash
- Signature verification: `verify_attestation()` + `verify_attestation_digests()`

### 5.4 Sovereign-Link / SecureKVStore
- Data at rest: **AES-256-GCM + Aura-7** (v=2 envelope)
- Session key rotation: SKRP v2 (HKDF-based)
- Atomic writes: `.tmp` → rename

### 5.5 Password Hashing
- All services: **bcrypt** (cost factor ≥ 12)
- New modules: **Argon2id** preferred (memory-hard)
- Never: MD5, SHA-1, unsalted SHA-256

### 5.6 Transport
- External: **TLS 1.3** with AES-256-GCM and ChaCha20-Poly1305 cipher suites
- Internal (zero-trust): mTLS with Ed25519 certificates
- Minimum TLS version: 1.2 (1.3 preferred)

---

## 6. Test Vectors

Run `Aura7TestVectors.java` to generate official test vectors:
```bash
javac -cp . Aura7TestVectors.java
java com.royal.crypto.aura7.Aura7TestVectors
```

Cross-language validation: the Python implementation in
`src/python/royal_crypto/crypto_service.py` must produce identical
output for TV-1 through TV-6.

---

## 7. Migration Plan

### Phase 1 (Current): Layered encryption
- All new writes use v=2 (AES-GCM + Aura-7)
- `decrypt_auto()` handles both v=1 and v=2
- v=1 data is re-encrypted on read

### Phase 2 (3-6 months): AES-GCM primary
- Aura-7 layer becomes optional (feature flag)
- Batch migration job re-encrypts all v=1 data

### Phase 3 (6-12 months): Aura-7 removed from data path
- All data is v=2 AES-GCM only
- Aura-7 retained as research artifact

---

## 8. Compliance Notes

- **FIPS 140-2/3:** AES-256-GCM and SHA-256/512 are FIPS-approved.
  Aura-7 is not FIPS-approved. For FIPS environments, use `AES_GCM_ONLY` mode.
- **GDPR:** Encryption at rest satisfies Article 32 technical measures.
- **SOC 2:** Key rotation procedures documented in `infra/ops/secrets-rotation.md`.
- **PCI-DSS:** AES-256 satisfies Requirement 3.5 for cardholder data protection.
