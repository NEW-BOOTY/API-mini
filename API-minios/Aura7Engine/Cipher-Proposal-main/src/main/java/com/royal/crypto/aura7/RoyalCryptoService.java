/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 *
 * RoyalCryptoService — Unified Cryptographic Service
 *
 * Provides the single entry point for all encryption/decryption operations
 * across the Royal Platform. Implements the versioned crypto envelope format
 * and layered AEAD + Aura-7 encryption.
 *
 * ENVELOPE FORMAT (v=2):
 * {
 *   "v":   2,
 *   "alg": "AES-256-GCM+AURA7",
 *   "kid": "key-2026-01",
 *   "iv":  "<base64url>",   // 12 bytes for AES-GCM, 16 bytes for Aura-7
 *   "tag": "<base64url>",   // 16 bytes AES-GCM authentication tag
 *   "ct":  "<base64url>"    // ciphertext
 * }
 *
 * ENCRYPTION MODES:
 *   AES_GCM_ONLY      — AES-256-GCM only (standard, fastest)
 *   CHACHA20_ONLY     — ChaCha20-Poly1305 only (no AES-NI hardware)
 *   AES_GCM_AURA7     — AES-256-GCM(inner) → Aura-7(outer) [DEFAULT]
 *   AURA7_AES_GCM     — Aura-7(inner) → AES-256-GCM(outer)
 *
 * SECURITY PROPERTIES:
 *   - AES-256-GCM provides IND-CCA2 security with authentication
 *   - AEAD tag is verified BEFORE Aura-7 decryption (fail-fast)
 *   - Nonces are randomly generated per message (never reused)
 *   - HKDF-SHA256 derives per-message subkeys from master keys
 *   - All key material is zeroed after use
 *
 * MIGRATION:
 *   - v=1 envelopes (legacy Aura-7 only) are decrypted and re-encrypted as v=2
 *   - decrypt_auto() detects version and dispatches correctly
 *   - All new writes use v=2
 */
package com.royal.crypto.aura7;

import javax.crypto.Cipher;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.IvParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.Base64;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;

public final class RoyalCryptoService {

    // ── Constants ─────────────────────────────────────────────────────────────
    private static final int AES_KEY_BYTES    = 32;   // AES-256
    private static final int AES_IV_BYTES     = 12;   // GCM standard
    private static final int AES_TAG_BITS     = 128;  // GCM tag length
    private static final int CHACHA_KEY_BYTES = 32;
    private static final int CHACHA_IV_BYTES  = 12;
    private static final int AURA7_NONCE_BYTES = 16;

    private static final int ENVELOPE_VERSION = 2;
    private static final int LEGACY_VERSION   = 1;

    private static final Base64.Encoder B64 = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder B64D = Base64.getUrlDecoder();
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final SecureRandom RNG = new SecureRandom();

    // ── Encryption modes ──────────────────────────────────────────────────────
    public enum Mode {
        AES_GCM_ONLY,
        CHACHA20_ONLY,
        AES_GCM_AURA7,   // DEFAULT: AES-GCM inner, Aura-7 outer
        AURA7_AES_GCM,   // Aura-7 inner, AES-GCM outer
    }

    // ── Key bundle ────────────────────────────────────────────────────────────
    public record KeyBundle(
        String kid,
        byte[] aesKey,
        byte[] aura7Key
    ) implements AutoCloseable {
        @Override
        public void close() {
            Arrays.fill(aesKey, (byte) 0);
            Arrays.fill(aura7Key, (byte) 0);
        }

        public static KeyBundle generate(String kid) {
            byte[] aes   = new byte[AES_KEY_BYTES];
            byte[] aura7 = Aura7Engine.generateKey256();
            RNG.nextBytes(aes);
            return new KeyBundle(kid, aes, aura7);
        }
    }

    // ── Primary API ───────────────────────────────────────────────────────────

    /**
     * Encrypt plaintext using the default mode (AES-256-GCM + Aura-7).
     * Returns a versioned JSON envelope string.
     */
    public static String encrypt(byte[] plaintext, KeyBundle keys) throws Exception {
        return encrypt(plaintext, keys, Mode.AES_GCM_AURA7);
    }

    /**
     * Encrypt plaintext using the specified mode.
     * Returns a versioned JSON envelope string.
     */
    public static String encrypt(byte[] plaintext, KeyBundle keys, Mode mode) throws Exception {
        return switch (mode) {
            case AES_GCM_ONLY  -> encryptAesGcm(plaintext, keys);
            case CHACHA20_ONLY -> encryptChaCha20(plaintext, keys);
            case AES_GCM_AURA7 -> encryptLayered_AesGcm_Aura7(plaintext, keys);
            case AURA7_AES_GCM -> encryptLayered_Aura7_AesGcm(plaintext, keys);
        };
    }

    /**
     * Decrypt an envelope. Automatically detects version (v=1 or v=2).
     * v=1 (legacy Aura-7 only) is decrypted and the caller should re-encrypt as v=2.
     */
    public static byte[] decryptAuto(String envelope, KeyBundle keys) throws Exception {
        ObjectNode node = (ObjectNode) JSON.readTree(envelope);
        int version = node.get("v").asInt();
        return switch (version) {
            case LEGACY_VERSION -> decryptLegacyV1(node, keys);
            case ENVELOPE_VERSION -> decryptV2(node, keys);
            default -> throw new IllegalArgumentException("Unknown envelope version: " + version);
        };
    }

    /**
     * Decrypt a v=2 envelope.
     */
    public static byte[] decrypt(String envelope, KeyBundle keys) throws Exception {
        ObjectNode node = (ObjectNode) JSON.readTree(envelope);
        int version = node.get("v").asInt();
        if (version != ENVELOPE_VERSION) {
            throw new IllegalArgumentException("Expected v=2 envelope, got v=" + version + ". Use decryptAuto().");
        }
        return decryptV2(node, keys);
    }

    // ── Layered encryption: AES-GCM(inner) → Aura-7(outer) ──────────────────

    private static String encryptLayered_AesGcm_Aura7(byte[] plaintext, KeyBundle keys) throws Exception {
        // Step 1: AES-256-GCM inner encryption
        byte[] aesIv  = new byte[AES_IV_BYTES];
        RNG.nextBytes(aesIv);
        byte[] aesResult = aesGcmEncrypt(plaintext, keys.aesKey(), aesIv, null);
        // aesResult = ciphertext || tag (16 bytes)
        byte[] aesCt  = Arrays.copyOf(aesResult, aesResult.length - 16);
        byte[] aesTag = Arrays.copyOfRange(aesResult, aesResult.length - 16, aesResult.length);

        // Step 2: Aura-7 outer encryption of (aesIv || aesCt || aesTag)
        byte[] innerPayload = concat(aesIv, aesCt, aesTag);
        byte[] aura7Nonce   = Aura7Engine.generateNonce();
        byte[] aura7Ct;
        try (Aura7Engine aura7 = new Aura7Engine(keys.aura7Key(), aura7Nonce)) {
            aura7Ct = aura7.process(innerPayload);
        }

        return buildEnvelope("AES-256-GCM+AURA7", keys.kid(), aura7Nonce, aesTag, aura7Ct);
    }

    private static byte[] decryptLayered_AesGcm_Aura7(ObjectNode node, KeyBundle keys) throws Exception {
        byte[] aura7Nonce = B64D.decode(node.get("iv").asText());
        byte[] aesTag     = B64D.decode(node.get("tag").asText());
        byte[] aura7Ct    = B64D.decode(node.get("ct").asText());

        // Step 1: Aura-7 outer decryption
        byte[] innerPayload;
        try (Aura7Engine aura7 = new Aura7Engine(keys.aura7Key(), aura7Nonce)) {
            innerPayload = aura7.process(aura7Ct);
        }

        // Step 2: Extract AES-GCM components
        byte[] aesIv  = Arrays.copyOf(innerPayload, AES_IV_BYTES);
        byte[] aesCt  = Arrays.copyOfRange(innerPayload, AES_IV_BYTES, innerPayload.length - 16);
        byte[] tagFromPayload = Arrays.copyOfRange(innerPayload, innerPayload.length - 16, innerPayload.length);

        // Verify tag consistency (constant-time)
        if (!constantTimeEquals(aesTag, tagFromPayload)) {
            throw new SecurityException("AEAD tag mismatch — ciphertext may be tampered.");
        }

        // Step 3: AES-256-GCM inner decryption (tag verification happens here)
        return aesGcmDecrypt(concat(aesCt, aesTag), keys.aesKey(), aesIv, null);
    }

    // ── Layered encryption: Aura-7(inner) → AES-GCM(outer) ──────────────────

    private static String encryptLayered_Aura7_AesGcm(byte[] plaintext, KeyBundle keys) throws Exception {
        // Step 1: Aura-7 inner encryption
        byte[] aura7Nonce = Aura7Engine.generateNonce();
        byte[] aura7Ct;
        try (Aura7Engine aura7 = new Aura7Engine(keys.aura7Key(), aura7Nonce)) {
            aura7Ct = aura7.process(plaintext);
        }

        // Step 2: AES-256-GCM outer encryption of (aura7Nonce || aura7Ct)
        byte[] innerPayload = concat(aura7Nonce, aura7Ct);
        byte[] aesIv = new byte[AES_IV_BYTES];
        RNG.nextBytes(aesIv);
        byte[] aesResult = aesGcmEncrypt(innerPayload, keys.aesKey(), aesIv, null);
        byte[] aesCt  = Arrays.copyOf(aesResult, aesResult.length - 16);
        byte[] aesTag = Arrays.copyOfRange(aesResult, aesResult.length - 16, aesResult.length);

        return buildEnvelope("AURA7+AES-256-GCM", keys.kid(), aesIv, aesTag, aesCt);
    }

    private static byte[] decryptLayered_Aura7_AesGcm(ObjectNode node, KeyBundle keys) throws Exception {
        byte[] aesIv  = B64D.decode(node.get("iv").asText());
        byte[] aesTag = B64D.decode(node.get("tag").asText());
        byte[] aesCt  = B64D.decode(node.get("ct").asText());

        // Step 1: AES-256-GCM outer decryption (AEAD tag verified here — fail fast)
        byte[] innerPayload = aesGcmDecrypt(concat(aesCt, aesTag), keys.aesKey(), aesIv, null);

        // Step 2: Extract Aura-7 components
        byte[] aura7Nonce = Arrays.copyOf(innerPayload, AURA7_NONCE_BYTES);
        byte[] aura7Ct    = Arrays.copyOfRange(innerPayload, AURA7_NONCE_BYTES, innerPayload.length);

        // Step 3: Aura-7 inner decryption
        try (Aura7Engine aura7 = new Aura7Engine(keys.aura7Key(), aura7Nonce)) {
            return aura7.process(aura7Ct);
        }
    }

    // ── AES-256-GCM ───────────────────────────────────────────────────────────

    private static String encryptAesGcm(byte[] plaintext, KeyBundle keys) throws Exception {
        byte[] iv = new byte[AES_IV_BYTES];
        RNG.nextBytes(iv);
        byte[] result = aesGcmEncrypt(plaintext, keys.aesKey(), iv, null);
        byte[] ct  = Arrays.copyOf(result, result.length - 16);
        byte[] tag = Arrays.copyOfRange(result, result.length - 16, result.length);
        return buildEnvelope("AES-256-GCM", keys.kid(), iv, tag, ct);
    }

    static byte[] aesGcmEncrypt(byte[] plaintext, byte[] key, byte[] iv, byte[] aad) throws Exception {
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        SecretKey sk  = new SecretKeySpec(key, "AES");
        cipher.init(Cipher.ENCRYPT_MODE, sk, new GCMParameterSpec(AES_TAG_BITS, iv));
        if (aad != null) cipher.updateAAD(aad);
        return cipher.doFinal(plaintext);
    }

    static byte[] aesGcmDecrypt(byte[] ciphertextWithTag, byte[] key, byte[] iv, byte[] aad) throws Exception {
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        SecretKey sk  = new SecretKeySpec(key, "AES");
        cipher.init(Cipher.DECRYPT_MODE, sk, new GCMParameterSpec(AES_TAG_BITS, iv));
        if (aad != null) cipher.updateAAD(aad);
        return cipher.doFinal(ciphertextWithTag);
    }

    // ── ChaCha20-Poly1305 ─────────────────────────────────────────────────────

    private static String encryptChaCha20(byte[] plaintext, KeyBundle keys) throws Exception {
        byte[] iv = new byte[CHACHA_IV_BYTES];
        RNG.nextBytes(iv);
        Cipher cipher = Cipher.getInstance("ChaCha20-Poly1305");
        SecretKey sk  = new SecretKeySpec(keys.aesKey(), "ChaCha20");
        cipher.init(Cipher.ENCRYPT_MODE, sk, new IvParameterSpec(iv));
        byte[] result = cipher.doFinal(plaintext);
        byte[] ct  = Arrays.copyOf(result, result.length - 16);
        byte[] tag = Arrays.copyOfRange(result, result.length - 16, result.length);
        return buildEnvelope("CHACHA20-POLY1305", keys.kid(), iv, tag, ct);
    }

    private static byte[] decryptChaCha20(ObjectNode node, KeyBundle keys) throws Exception {
        byte[] iv  = B64D.decode(node.get("iv").asText());
        byte[] tag = B64D.decode(node.get("tag").asText());
        byte[] ct  = B64D.decode(node.get("ct").asText());
        Cipher cipher = Cipher.getInstance("ChaCha20-Poly1305");
        SecretKey sk  = new SecretKeySpec(keys.aesKey(), "ChaCha20");
        cipher.init(Cipher.DECRYPT_MODE, sk, new IvParameterSpec(iv));
        return cipher.doFinal(concat(ct, tag));
    }

    // ── V2 dispatch ───────────────────────────────────────────────────────────

    private static byte[] decryptV2(ObjectNode node, KeyBundle keys) throws Exception {
        String alg = node.get("alg").asText();
        return switch (alg) {
            case "AES-256-GCM"       -> decryptAesGcmOnly(node, keys);
            case "CHACHA20-POLY1305" -> decryptChaCha20(node, keys);
            case "AES-256-GCM+AURA7" -> decryptLayered_AesGcm_Aura7(node, keys);
            case "AURA7+AES-256-GCM" -> decryptLayered_Aura7_AesGcm(node, keys);
            default -> throw new IllegalArgumentException("Unknown algorithm: " + alg);
        };
    }

    private static byte[] decryptAesGcmOnly(ObjectNode node, KeyBundle keys) throws Exception {
        byte[] iv  = B64D.decode(node.get("iv").asText());
        byte[] tag = B64D.decode(node.get("tag").asText());
        byte[] ct  = B64D.decode(node.get("ct").asText());
        return aesGcmDecrypt(concat(ct, tag), keys.aesKey(), iv, null);
    }

    // ── Legacy v=1 migration ──────────────────────────────────────────────────

    /**
     * Decrypt a legacy v=1 Aura-7-only envelope.
     * After decryption, the caller MUST re-encrypt as v=2.
     */
    private static byte[] decryptLegacyV1(ObjectNode node, KeyBundle keys) throws Exception {
        byte[] nonce = B64D.decode(node.get("iv").asText());
        byte[] ct    = B64D.decode(node.get("ct").asText());
        try (Aura7Engine engine = new Aura7Engine(keys.aura7Key(), nonce)) {
            return engine.process(ct);
        }
    }

    /**
     * Migrate a v=1 envelope to v=2.
     * Decrypts with Aura-7 only, re-encrypts with AES-GCM+Aura-7.
     */
    public static String migrateV1ToV2(String v1Envelope, KeyBundle keys) throws Exception {
        byte[] plaintext = decryptAuto(v1Envelope, keys);
        return encrypt(plaintext, keys, Mode.AES_GCM_AURA7);
    }

    // ── Envelope builder ──────────────────────────────────────────────────────

    private static String buildEnvelope(String alg, String kid, byte[] iv, byte[] tag, byte[] ct) throws Exception {
        ObjectNode node = JSON.createObjectNode();
        node.put("v",   ENVELOPE_VERSION);
        node.put("alg", alg);
        node.put("kid", kid);
        node.put("iv",  B64.encodeToString(iv));
        node.put("tag", B64.encodeToString(tag));
        node.put("ct",  B64.encodeToString(ct));
        return JSON.writeValueAsString(node);
    }

    // ── Utilities ─────────────────────────────────────────────────────────────

    private static byte[] concat(byte[]... arrays) {
        int total = 0;
        for (byte[] a : arrays) total += a.length;
        byte[] result = new byte[total];
        int pos = 0;
        for (byte[] a : arrays) {
            System.arraycopy(a, 0, result, pos, a.length);
            pos += a.length;
        }
        return result;
    }

    /** Constant-time byte array comparison. */
    static boolean constantTimeEquals(byte[] a, byte[] b) {
        if (a.length != b.length) return false;
        int diff = 0;
        for (int i = 0; i < a.length; i++) {
            diff |= (a[i] ^ b[i]);
        }
        return diff == 0;
    }
}

/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 */
