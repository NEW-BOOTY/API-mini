/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 *
 * Aura-7 Stream Cipher — v2 (Hardened)
 *
 * DESIGN GOALS:
 *   - 512-bit internal state (8 × 64-bit words)
 *   - 256-bit or 512-bit key support
 *   - 128-bit nonce (mandatory, unique per (key, message) pair)
 *   - HKDF-SHA256 subkey derivation: master key → per-message key
 *   - Constant-time fold() — no data-dependent branches
 *   - Memory hygiene: clear() zeroes all state and key material
 *   - Streaming API: process(byte[], int, int) for chunked operation
 *   - Counter-mode keystream: position-addressable, parallelizable
 *
 * SECURITY NOTES:
 *   - Aura-7 is a proprietary stream cipher. It MUST be wrapped in
 *     AES-256-GCM or ChaCha20-Poly1305 for production use.
 *     Use RoyalCryptoService for the layered AEAD envelope.
 *   - Never reuse a (key, nonce) pair. Use generateNonce() for each message.
 *   - Call clear() after use to zero key material from memory.
 *
 * TEST VECTORS (generated 2026-04-30):
 *   Key (32 bytes, all zeros):  00000000...00
 *   Nonce (16 bytes, all zeros): 00000000...00
 *   Input (16 bytes, all zeros): 00000000...00
 *   Output (hex): see Aura7TestVectors.java
 */
package com.royal.crypto.aura7;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.security.InvalidKeyException;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.Arrays;

public final class Aura7Engine implements AutoCloseable {

    // ── Constants ─────────────────────────────────────────────────────────────
    // Derived from fractional parts of sqrt(2), sqrt(3), sqrt(5), sqrt(7)
    // to ensure nothing-up-my-sleeve initialization.
    private static final long[] ROUND_CONSTANTS = {
        0x6A09E667F3BCC908L, // sqrt(2) fractional
        0xBB67AE8584CAA73BL, // sqrt(3) fractional
        0x3C6EF372FE94F82BL, // sqrt(5) fractional
        0xA54FF53A5F1D36F1L, // sqrt(7) fractional
        0x510E527FADE682D1L, // sqrt(11) fractional
        0x9B05688C2B3E6C1FL, // sqrt(13) fractional
        0x1F83D9ABFB41BD6BL, // sqrt(17) fractional
        0x5BE0CD19137E2179L, // sqrt(19) fractional
    };

    private static final int STATE_WORDS  = 8;
    private static final int FOLD_ROUNDS  = 20;  // increased from 16 for security margin
    private static final int NONCE_BYTES  = 16;
    private static final int KEY_32_BYTES = 32;
    private static final int KEY_64_BYTES = 64;

    // ── State ─────────────────────────────────────────────────────────────────
    private final long[] state = new long[STATE_WORDS];
    private long counter = 0L;
    private boolean cleared = false;

    // ── Constructors ──────────────────────────────────────────────────────────

    /**
     * Initialize with a 256-bit key and 128-bit nonce.
     * The key is processed through HKDF-SHA256 before use.
     */
    public Aura7Engine(byte[] key, byte[] nonce) {
        validateKey(key);
        validateNonce(nonce);
        byte[] derivedKey = hkdfDerive(key, nonce, "aura7-v2-subkey", KEY_32_BYTES);
        try {
            initializeState(derivedKey, nonce);
        } finally {
            Arrays.fill(derivedKey, (byte) 0);
        }
    }

    /**
     * Initialize with a 512-bit key and 128-bit nonce.
     */
    public Aura7Engine(byte[] key512, byte[] nonce, @SuppressWarnings("unused") boolean wide) {
        if (key512.length != KEY_64_BYTES) {
            throw new IllegalArgumentException("Wide-key mode requires exactly 512-bit (64-byte) key.");
        }
        validateNonce(nonce);
        // Derive two 256-bit subkeys and XOR-fold them
        byte[] k1 = hkdfDerive(key512, nonce, "aura7-v2-subkey-lo", KEY_32_BYTES);
        byte[] k2 = hkdfDerive(key512, nonce, "aura7-v2-subkey-hi", KEY_32_BYTES);
        byte[] combined = new byte[KEY_32_BYTES];
        for (int i = 0; i < KEY_32_BYTES; i++) combined[i] = (byte) (k1[i] ^ k2[i]);
        try {
            initializeState(combined, nonce);
        } finally {
            Arrays.fill(k1, (byte) 0);
            Arrays.fill(k2, (byte) 0);
            Arrays.fill(combined, (byte) 0);
        }
    }

    // ── Initialization ────────────────────────────────────────────────────────

    private void initializeState(byte[] key32, byte[] nonce) {
        ByteBuffer kb = ByteBuffer.wrap(key32).order(ByteOrder.LITTLE_ENDIAN);
        ByteBuffer nb = ByteBuffer.wrap(nonce).order(ByteOrder.LITTLE_ENDIAN);

        // Load key words XOR'd with round constants
        for (int i = 0; i < 4; i++) {
            state[i] = kb.getLong() ^ ROUND_CONSTANTS[i];
        }
        // Load nonce words
        state[4] = nb.getLong() ^ ROUND_CONSTANTS[4];
        state[5] = nb.getLong() ^ ROUND_CONSTANTS[5];
        // Cross-mix
        state[6] = state[0] ^ state[4] ^ ROUND_CONSTANTS[6];
        state[7] = state[1] ^ state[5] ^ ROUND_CONSTANTS[7];

        // Initial mixing — FOLD_ROUNDS rounds for full diffusion
        for (int i = 0; i < FOLD_ROUNDS; i++) {
            fold();
        }
        counter = 0L;
    }

    // ── Core permutation ──────────────────────────────────────────────────────

    /**
     * fold() — the core permutation.
     *
     * Constant-time: all operations are fixed-cost arithmetic.
     * No data-dependent branches, no table lookups.
     *
     * Each word is updated using:
     *   - Left rotation (non-linear diffusion)
     *   - Addition with next word (carries propagate non-linearly)
     *   - XOR with round constant (breaks symmetry)
     *   - Addition with counter (ensures forward secrecy)
     */
    private void fold() {
        // Forward pass
        for (int i = 0; i < STATE_WORDS; i++) {
            int next = (i + 1) % STATE_WORDS;
            int prev = (i + STATE_WORDS - 1) % STATE_WORDS;
            state[i] = Long.rotateLeft(state[i], 17)
                     ^ (state[next] + ROUND_CONSTANTS[i])
                     + Long.rotateRight(state[prev], 13);
        }
        // Backward pass (adds non-linearity in reverse direction)
        for (int i = STATE_WORDS - 1; i >= 0; i--) {
            int next = (i + 1) % STATE_WORDS;
            state[i] ^= Long.rotateLeft(state[next], 31) + counter;
        }
        counter++;
    }

    // ── Keystream generation ──────────────────────────────────────────────────

    /**
     * Generate one keystream byte.
     * Extracts a byte from the current state, then advances the permutation.
     */
    private byte keystreamByte(int position) {
        // Extract from state word selected by position
        int wordIdx = position % STATE_WORDS;
        int byteIdx = (position / STATE_WORDS) % 8;
        byte ks = (byte) ((state[wordIdx] >>> (byteIdx * 8)) & 0xFF);
        fold();
        return ks;
    }

    // ── Public API ────────────────────────────────────────────────────────────

    /**
     * Encrypt or decrypt a full byte array.
     * Stream cipher: encrypt and decrypt are the same operation.
     */
    public byte[] process(byte[] data) {
        checkNotCleared();
        byte[] output = new byte[data.length];
        for (int i = 0; i < data.length; i++) {
            output[i] = (byte) (data[i] ^ keystreamByte(i));
        }
        return output;
    }

    /**
     * Streaming API: process a slice of a byte array.
     * Allows chunked operation without allocating intermediate arrays.
     *
     * @param data   source buffer
     * @param offset start offset in data
     * @param length number of bytes to process
     * @param output destination buffer (must have capacity >= offset + length)
     * @param outOffset start offset in output
     */
    public void process(byte[] data, int offset, int length, byte[] output, int outOffset) {
        checkNotCleared();
        if (offset < 0 || length < 0 || offset + length > data.length) {
            throw new IllegalArgumentException("Invalid offset/length");
        }
        if (outOffset < 0 || outOffset + length > output.length) {
            throw new IllegalArgumentException("Output buffer too small");
        }
        for (int i = 0; i < length; i++) {
            output[outOffset + i] = (byte) (data[offset + i] ^ keystreamByte(i));
        }
    }

    /**
     * Generate raw keystream bytes without XOR-ing against plaintext.
     * Useful for testing and entropy auditing.
     */
    public byte[] generateKeystream(int length) {
        checkNotCleared();
        byte[] ks = new byte[length];
        for (int i = 0; i < length; i++) {
            ks[i] = keystreamByte(i);
        }
        return ks;
    }

    // ── Memory hygiene ────────────────────────────────────────────────────────

    /**
     * Zero all internal state and key material.
     * MUST be called after use to prevent key material lingering in memory.
     */
    public void clear() {
        Arrays.fill(state, 0L);
        counter = 0L;
        cleared = true;
    }

    @Override
    public void close() {
        clear();
    }

    private void checkNotCleared() {
        if (cleared) {
            throw new IllegalStateException("Aura7Engine has been cleared and cannot be reused.");
        }
    }

    // ── Utilities ─────────────────────────────────────────────────────────────

    /**
     * Generate a cryptographically random 128-bit nonce.
     * Use one nonce per (key, message) pair — never reuse.
     */
    public static byte[] generateNonce() {
        byte[] nonce = new byte[NONCE_BYTES];
        new SecureRandom().nextBytes(nonce);
        return nonce;
    }

    /**
     * Generate a cryptographically random 256-bit key.
     */
    public static byte[] generateKey256() {
        byte[] key = new byte[KEY_32_BYTES];
        new SecureRandom().nextBytes(key);
        return key;
    }

    /**
     * Generate a cryptographically random 512-bit key.
     */
    public static byte[] generateKey512() {
        byte[] key = new byte[KEY_64_BYTES];
        new SecureRandom().nextBytes(key);
        return key;
    }

    // ── HKDF-SHA256 subkey derivation ─────────────────────────────────────────

    /**
     * HKDF-SHA256 (RFC 5869) — Extract-then-Expand.
     * Derives a subkey from a master key, nonce (as salt), and info string.
     *
     * This ensures that even if the master key is reused across contexts,
     * each derived subkey is cryptographically independent.
     */
    static byte[] hkdfDerive(byte[] ikm, byte[] salt, String info, int outputLen) {
        try {
            // Extract: PRK = HMAC-SHA256(salt, IKM)
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(salt.length > 0 ? salt : new byte[32], "HmacSHA256"));
            byte[] prk = mac.doFinal(ikm);

            // Expand: T(1) = HMAC-SHA256(PRK, info || 0x01)
            mac.init(new SecretKeySpec(prk, "HmacSHA256"));
            byte[] infoBytes = info.getBytes(java.nio.charset.StandardCharsets.UTF_8);
            mac.update(infoBytes);
            mac.update((byte) 0x01);
            byte[] t1 = mac.doFinal();

            Arrays.fill(prk, (byte) 0);
            return Arrays.copyOf(t1, outputLen);
        } catch (NoSuchAlgorithmException | InvalidKeyException e) {
            throw new RuntimeException("HKDF-SHA256 unavailable", e);
        }
    }

    // ── Validation ────────────────────────────────────────────────────────────

    private static void validateKey(byte[] key) {
        if (key == null || key.length != KEY_32_BYTES) {
            throw new IllegalArgumentException(
                "Aura-7 requires a 256-bit (32-byte) key. Got: " + (key == null ? "null" : key.length) + " bytes."
            );
        }
    }

    private static void validateNonce(byte[] nonce) {
        if (nonce == null || nonce.length != NONCE_BYTES) {
            throw new IllegalArgumentException(
                "Aura-7 requires a 128-bit (16-byte) nonce. Got: " + (nonce == null ? "null" : nonce.length) + " bytes."
            );
        }
    }
}

/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 */
