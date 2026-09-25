/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 *
 * Aura-7 Fuzzing Harness
 *
 * Differential fuzzing: compares Aura-7 v2 against itself across:
 *   - Random key/nonce/plaintext combinations
 *   - Edge cases: empty input, single byte, max-size buffers
 *   - Streaming vs. bulk API consistency
 *   - Memory hygiene: cleared engines must throw
 *   - Nonce uniqueness: different nonces must produce different output
 *
 * Run: mvn test -Dtest=Aura7FuzzTest
 */
package com.royal.crypto.aura7;

import org.junit.jupiter.api.RepeatedTest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.security.SecureRandom;
import java.util.Arrays;

import static org.junit.jupiter.api.Assertions.*;

class Aura7FuzzTest {

    private static final SecureRandom RNG = new SecureRandom();

    // ── Round-trip property ───────────────────────────────────────────────────

    @RepeatedTest(1000)
    void fuzz_roundTrip_randomInputs() {
        byte[] key   = Aura7Engine.generateKey256();
        byte[] nonce = Aura7Engine.generateNonce();
        byte[] msg   = randomBytes(RNG.nextInt(512) + 1);

        byte[] ct, pt;
        try (Aura7Engine enc = new Aura7Engine(key, nonce)) {
            ct = enc.process(msg);
        }
        try (Aura7Engine dec = new Aura7Engine(key, nonce)) {
            pt = dec.process(ct);
        }

        assertArrayEquals(msg, pt, "Round-trip failed for random input");
        Arrays.fill(key, (byte) 0);
    }

    // ── Edge cases ────────────────────────────────────────────────────────────

    @Test
    void fuzz_emptyInput_returnsEmptyOutput() {
        byte[] key   = new byte[32];
        byte[] nonce = new byte[16];
        try (Aura7Engine e = new Aura7Engine(key, nonce)) {
            byte[] out = e.process(new byte[0]);
            assertEquals(0, out.length);
        }
    }

    @Test
    void fuzz_singleByte_roundTrip() {
        byte[] key   = Aura7Engine.generateKey256();
        byte[] nonce = Aura7Engine.generateNonce();
        byte[] msg   = {(byte) 0xAB};
        byte[] ct, pt;
        try (Aura7Engine enc = new Aura7Engine(key, nonce)) { ct = enc.process(msg); }
        try (Aura7Engine dec = new Aura7Engine(key, nonce)) { pt = dec.process(ct); }
        assertArrayEquals(msg, pt);
    }

    @ParameterizedTest
    @ValueSource(ints = {1, 15, 16, 17, 31, 32, 63, 64, 127, 128, 255, 256, 1023, 1024, 65535})
    void fuzz_variousLengths_roundTrip(int length) {
        byte[] key   = Aura7Engine.generateKey256();
        byte[] nonce = Aura7Engine.generateNonce();
        byte[] msg   = randomBytes(length);
        byte[] ct, pt;
        try (Aura7Engine enc = new Aura7Engine(key, nonce)) { ct = enc.process(msg); }
        try (Aura7Engine dec = new Aura7Engine(key, nonce)) { pt = dec.process(ct); }
        assertArrayEquals(msg, pt, "Round-trip failed for length " + length);
    }

    // ── Streaming API consistency ─────────────────────────────────────────────

    @RepeatedTest(100)
    void fuzz_streamingApi_matchesBulk() {
        byte[] key   = Aura7Engine.generateKey256();
        byte[] nonce = Aura7Engine.generateNonce();
        byte[] msg   = randomBytes(RNG.nextInt(256) + 64);

        // Bulk
        byte[] bulkOut;
        try (Aura7Engine e = new Aura7Engine(key, nonce)) {
            bulkOut = e.process(msg);
        }

        // Streaming in random-sized chunks
        byte[] streamOut = new byte[msg.length];
        try (Aura7Engine e = new Aura7Engine(key, nonce)) {
            int pos = 0;
            while (pos < msg.length) {
                int chunk = Math.min(RNG.nextInt(32) + 1, msg.length - pos);
                e.process(msg, pos, chunk, streamOut, pos);
                pos += chunk;
            }
        }

        assertArrayEquals(bulkOut, streamOut, "Streaming output differs from bulk");
    }

    // ── Nonce uniqueness ──────────────────────────────────────────────────────

    @RepeatedTest(100)
    void fuzz_differentNonces_produceDifferentOutput() {
        byte[] key    = Aura7Engine.generateKey256();
        byte[] nonce1 = Aura7Engine.generateNonce();
        byte[] nonce2 = Aura7Engine.generateNonce();
        byte[] msg    = randomBytes(32);

        byte[] ct1, ct2;
        try (Aura7Engine e1 = new Aura7Engine(key, nonce1)) { ct1 = e1.process(msg); }
        try (Aura7Engine e2 = new Aura7Engine(key, nonce2)) { ct2 = e2.process(msg); }

        // With overwhelming probability, two random nonces produce different output
        assertFalse(Arrays.equals(ct1, ct2), "Same output for different nonces — nonce collision?");
    }

    @RepeatedTest(100)
    void fuzz_differentKeys_produceDifferentOutput() {
        byte[] key1  = Aura7Engine.generateKey256();
        byte[] key2  = Aura7Engine.generateKey256();
        byte[] nonce = Aura7Engine.generateNonce();
        byte[] msg   = randomBytes(32);

        byte[] ct1, ct2;
        try (Aura7Engine e1 = new Aura7Engine(key1, nonce)) { ct1 = e1.process(msg); }
        try (Aura7Engine e2 = new Aura7Engine(key2, nonce)) { ct2 = e2.process(msg); }

        assertFalse(Arrays.equals(ct1, ct2), "Same output for different keys");
    }

    // ── Memory hygiene ────────────────────────────────────────────────────────

    @Test
    void fuzz_clearedEngine_throwsOnUse() {
        byte[] key   = new byte[32];
        byte[] nonce = new byte[16];
        Aura7Engine engine = new Aura7Engine(key, nonce);
        engine.clear();
        assertThrows(IllegalStateException.class, () -> engine.process(new byte[]{1, 2, 3}));
    }

    @Test
    void fuzz_autoClose_clearsState() {
        byte[] key   = new byte[32];
        byte[] nonce = new byte[16];
        Aura7Engine engine;
        try (Aura7Engine e = new Aura7Engine(key, nonce)) {
            engine = e;
            e.process(new byte[]{1});
        }
        // After close(), engine should be cleared
        assertThrows(IllegalStateException.class, () -> engine.process(new byte[]{1}));
    }

    // ── Key validation ────────────────────────────────────────────────────────

    @Test
    void fuzz_shortKey_throwsIllegalArgument() {
        assertThrows(IllegalArgumentException.class,
            () -> new Aura7Engine(new byte[16], new byte[16]));
    }

    @Test
    void fuzz_longKey_throwsIllegalArgument() {
        assertThrows(IllegalArgumentException.class,
            () -> new Aura7Engine(new byte[48], new byte[16]));
    }

    @Test
    void fuzz_shortNonce_throwsIllegalArgument() {
        assertThrows(IllegalArgumentException.class,
            () -> new Aura7Engine(new byte[32], new byte[8]));
    }

    @Test
    void fuzz_nullKey_throwsIllegalArgument() {
        assertThrows(IllegalArgumentException.class,
            () -> new Aura7Engine(null, new byte[16]));
    }

    // ── Keystream statistical test (monobit) ──────────────────────────────────

    @Test
    void fuzz_keystream_monobitTest() {
        byte[] key   = Aura7Engine.generateKey256();
        byte[] nonce = Aura7Engine.generateNonce();
        byte[] ks;
        try (Aura7Engine e = new Aura7Engine(key, nonce)) {
            ks = e.generateKeystream(10_000);
        }

        int ones = 0;
        for (byte b : ks) ones += Integer.bitCount(b & 0xFF);
        int total = ks.length * 8;
        double ratio = (double) ones / total;

        // Should be close to 0.5 (within 3 sigma for 80000 bits: ~0.005)
        assertTrue(ratio > 0.48 && ratio < 0.52,
            String.format("Monobit test failed: ones ratio = %.4f (expected ~0.5)", ratio));
    }

    // ── RoyalCryptoService integration ───────────────────────────────────────

    @RepeatedTest(50)
    void fuzz_cryptoService_layeredRoundTrip() throws Exception {
        RoyalCryptoService.KeyBundle keys = RoyalCryptoService.KeyBundle.generate("test-kid");
        byte[] msg = randomBytes(RNG.nextInt(1024) + 1);

        for (RoyalCryptoService.Mode mode : RoyalCryptoService.Mode.values()) {
            String envelope = RoyalCryptoService.encrypt(msg, keys, mode);
            byte[] decrypted = RoyalCryptoService.decryptAuto(envelope, keys);
            assertArrayEquals(msg, decrypted, "Round-trip failed for mode: " + mode);
        }
        keys.close();
    }

    @Test
    void fuzz_cryptoService_v1Migration() throws Exception {
        // Build a fake v=1 envelope
        byte[] key   = Aura7Engine.generateKey256();
        byte[] nonce = Aura7Engine.generateNonce();
        byte[] msg   = "migrate me".getBytes();
        byte[] ct;
        try (Aura7Engine e = new Aura7Engine(key, nonce)) { ct = e.process(msg); }

        String v1 = String.format(
            "{\"v\":1,\"alg\":\"AURA7\",\"kid\":\"old\",\"iv\":\"%s\",\"tag\":\"\",\"ct\":\"%s\"}",
            java.util.Base64.getUrlEncoder().withoutPadding().encodeToString(nonce),
            java.util.Base64.getUrlEncoder().withoutPadding().encodeToString(ct)
        );

        RoyalCryptoService.KeyBundle keys = new RoyalCryptoService.KeyBundle("old", new byte[32], key);
        String v2 = RoyalCryptoService.migrateV1ToV2(v1, keys);

        // v2 envelope must decrypt correctly
        byte[] decrypted = RoyalCryptoService.decrypt(v2, keys);
        assertArrayEquals(msg, decrypted, "V1→V2 migration failed");
        keys.close();
        Arrays.fill(key, (byte) 0);
    }

    // ── Helpers ───────────────────────────────────────────────────────────────

    private static byte[] randomBytes(int len) {
        byte[] b = new byte[len];
        RNG.nextBytes(b);
        return b;
    }
}

/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 */
