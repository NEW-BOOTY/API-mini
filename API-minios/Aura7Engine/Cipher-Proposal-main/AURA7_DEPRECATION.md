# Aura-7 Cipher — Security Assessment & Deprecation Plan

**Copyright © 2025 Devin B. Royal. All Rights Reserved.**

---

## Why Aura-7 Cannot Be the Sole Encryption Layer

The Aura-7 cipher is an original, proprietary stream cipher implemented in Java.
It has not undergone public peer review, formal security analysis, or cryptographic
auditing by independent experts. This is not a criticism of the implementation —
it is a fundamental property of any novel cryptographic primitive.

**The core problem:** Cryptographic security cannot be self-assessed. History is
full of ciphers that appeared secure to their designers but were broken by
independent analysis (RC4, A5/1, LFSR-based designs). The only way to establish
confidence in a cipher is through years of public scrutiny by the cryptographic
community.

**Specific risks with Aura-7 as currently implemented:**

1. **No test vectors.** There are no published test vectors proving the cipher
   produces deterministic, correct output across implementations. This makes
   interoperability and correctness verification impossible.

2. **Non-standard "folding" rounds.** The mixing function uses rotation and XOR
   operations that have not been analyzed for differential or linear cryptanalysis
   resistance.

3. **No formal security proof.** There is no proof that Aura-7 achieves IND-CPA
   (indistinguishability under chosen-plaintext attack) or IND-CCA2 security.

4. **Key stream bias risk.** Stream ciphers are particularly sensitive to keystream
   bias. Without statistical analysis (NIST SP 800-22 test suite), we cannot
   confirm the keystream is indistinguishable from random.

**The standard recommendation:** Use AES-256-GCM (authenticated encryption) or
ChaCha20-Poly1305 for all production encryption. Both are:
- Standardized (NIST, RFC 8439)
- Peer-reviewed by thousands of cryptographers
- Implemented in audited libraries (Java: `javax.crypto`, Python: `cryptography`)
- Hardware-accelerated on modern CPUs

---

## Migration Plan

### Phase 1 — Layered encryption (immediate, backward compatible)

Wrap Aura-7 output with AES-256-GCM. This means data is encrypted by both
ciphers. Even if Aura-7 is broken, AES-256-GCM provides the security guarantee.

```java
// In Cipher-Proposal-main: wrap Aura7Engine output with AES-GCM
import javax.crypto.Cipher;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.security.SecureRandom;

public class HardenedEncryption {
    private static final int GCM_IV_LENGTH  = 12;
    private static final int GCM_TAG_LENGTH = 128;

    /**
     * Encrypt data using AES-256-GCM (primary) + Aura-7 (secondary layer).
     * The AES-GCM layer provides the cryptographic security guarantee.
     * The Aura-7 layer provides defense-in-depth.
     */
    public static byte[] encrypt(byte[] plaintext, byte[] aesKey, byte[] aura7Key, byte[] aura7Nonce) throws Exception {
        // Layer 1: Aura-7 (proprietary layer)
        Aura7Engine aura7 = new Aura7Engine(aura7Key, aura7Nonce);
        byte[] aura7Output = aura7.process(plaintext);

        // Layer 2: AES-256-GCM (standard, peer-reviewed layer)
        byte[] iv = new byte[GCM_IV_LENGTH];
        new SecureRandom().nextBytes(iv);

        SecretKey key = new SecretKeySpec(aesKey, "AES");
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.ENCRYPT_MODE, key, new GCMParameterSpec(GCM_TAG_LENGTH, iv));
        byte[] ciphertext = cipher.doFinal(aura7Output);

        // Prepend IV to ciphertext
        byte[] result = new byte[iv.length + ciphertext.length];
        System.arraycopy(iv, 0, result, 0, iv.length);
        System.arraycopy(ciphertext, 0, result, iv.length, ciphertext.length);
        return result;
    }

    public static byte[] decrypt(byte[] ciphertext, byte[] aesKey, byte[] aura7Key, byte[] aura7Nonce) throws Exception {
        // Extract IV
        byte[] iv = new byte[GCM_IV_LENGTH];
        System.arraycopy(ciphertext, 0, iv, 0, GCM_IV_LENGTH);
        byte[] actualCiphertext = new byte[ciphertext.length - GCM_IV_LENGTH];
        System.arraycopy(ciphertext, GCM_IV_LENGTH, actualCiphertext, 0, actualCiphertext.length);

        // Layer 2: AES-256-GCM decrypt
        SecretKey key = new SecretKeySpec(aesKey, "AES");
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(GCM_TAG_LENGTH, iv));
        byte[] aura7Output = cipher.doFinal(actualCiphertext);

        // Layer 1: Aura-7 decrypt (stream cipher: same operation as encrypt)
        Aura7Engine aura7 = new Aura7Engine(aura7Key, aura7Nonce);
        return aura7.process(aura7Output);
    }
}
```

### Phase 2 — AES-GCM primary, Aura-7 optional (3-6 months)

Update all encryption calls to use AES-256-GCM as the primary cipher.
Aura-7 becomes an optional additional layer, disabled by default.

```java
// Feature flag
boolean ENABLE_AURA7_LAYER = Boolean.parseBoolean(
    System.getenv().getOrDefault("ENABLE_AURA7_LAYER", "false")
);
```

### Phase 3 — Aura-7 removed from data path (6-12 months)

After all data encrypted with Aura-7 has been re-encrypted with AES-GCM only,
remove Aura-7 from the encryption path entirely.

Aura-7 may be retained as a research artifact and for use in non-security-critical
applications (e.g., obfuscation, watermarking) where peer review is not required.

---

## Where Aura-7 Is Currently Used

| Location | Usage | Migration Priority |
|----------|-------|-------------------|
| `Cipher-Proposal-main/Aura7Engine.java` | Core cipher implementation | Phase 1 |
| `Aura7Engine/Aura7Engine.java` | Duplicate implementation | Phase 1 |
| `Cipher-Proposal-main/SecureKVStore.java` | Key-value store encryption | Phase 2 |
| `Cipher-Proposal-main/HSMLink.java` | HSM communication | Phase 2 |
| `Aura7Engine/Sovereign-Link*/` | Sovereign-Link node encryption | Phase 2 |

---

## Test Vectors (Required Before Any Production Use)

Before using Aura-7 in any capacity, generate and publish test vectors:

```java
// Generate test vectors
public class Aura7TestVectors {
    public static void main(String[] args) {
        byte[] key   = new byte[32]; // all zeros
        byte[] nonce = new byte[16]; // all zeros
        byte[] input = new byte[64]; // all zeros

        Aura7Engine engine = new Aura7Engine(key, nonce);
        byte[] output = engine.process(input);

        System.out.println("Key:    " + bytesToHex(key));
        System.out.println("Nonce:  " + bytesToHex(nonce));
        System.out.println("Input:  " + bytesToHex(input));
        System.out.println("Output: " + bytesToHex(output));
        // Publish these values so independent implementations can verify
    }
}
```

Run the NIST SP 800-22 statistical test suite against 1MB of Aura-7 keystream
to check for statistical bias before any production deployment.
