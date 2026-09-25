/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 *
 * KeyRotationManager v2 — Session key rotation for Sovereign-Link streams.
 *
 * CHANGES FROM v1:
 *   - Uses RoyalCryptoService (AES-GCM + Aura-7) instead of bare Aura-7
 *   - HKDF-SHA256 derives next key from current key + random salt
 *   - Key IDs (kid) incremented on each rotation for audit trail
 *   - Old key material zeroed after rotation
 *   - Rotation threshold configurable via constructor
 *   - Thread-safe via synchronized methods
 *
 * ROTATION PROTOCOL (SKRP v2):
 *   1. Generate 32-byte random salt via SecureRandom
 *   2. Derive next AES key:   K_aes_next  = HKDF(K_aes_curr,  salt, "skrp-aes-v2",   32)
 *   3. Derive next Aura7 key: K_a7_next   = HKDF(K_a7_curr,   salt, "skrp-aura7-v2", 32)
 *   4. Zero old keys
 *   5. Increment key ID
 */
package com.royal.crypto.aura7;

import java.security.SecureRandom;
import java.util.Arrays;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicLong;

public final class KeyRotationManager {

    private static final int DEFAULT_ROTATION_THRESHOLD = 10_000;
    private static final int SALT_BYTES = 32;

    private final int rotationThreshold;
    private final SecureRandom rng = new SecureRandom();
    private final AtomicLong packetCount = new AtomicLong(0);
    private final AtomicInteger keyVersion = new AtomicInteger(1);

    private volatile RoyalCryptoService.KeyBundle currentKeys;

    public KeyRotationManager(RoyalCryptoService.KeyBundle initialKeys) {
        this(initialKeys, DEFAULT_ROTATION_THRESHOLD);
    }

    public KeyRotationManager(RoyalCryptoService.KeyBundle initialKeys, int rotationThreshold) {
        this.currentKeys        = initialKeys;
        this.rotationThreshold  = rotationThreshold;
    }

    /**
     * Encrypt a packet using the current key bundle.
     * Triggers key rotation if the packet count threshold is reached.
     */
    public synchronized String encryptPacket(byte[] plaintext) throws Exception {
        if (packetCount.incrementAndGet() >= rotationThreshold) {
            rotateKeys();
        }
        return RoyalCryptoService.encrypt(plaintext, currentKeys);
    }

    /**
     * Decrypt a packet. Uses decryptAuto() to handle any envelope version.
     */
    public synchronized byte[] decryptPacket(String envelope) throws Exception {
        return RoyalCryptoService.decryptAuto(envelope, currentKeys);
    }

    /**
     * Force an immediate key rotation.
     */
    public synchronized void rotateKeys() {
        System.out.printf("[SKRP v2] Rotating keys at packet %d (version %d → %d)%n",
            packetCount.get(), keyVersion.get(), keyVersion.get() + 1);

        byte[] salt = new byte[SALT_BYTES];
        rng.nextBytes(salt);

        // Derive next keys via HKDF
        byte[] nextAesKey   = Aura7Engine.hkdfDerive(currentKeys.aesKey(),   salt, "skrp-aes-v2",   32);
        byte[] nextAura7Key = Aura7Engine.hkdfDerive(currentKeys.aura7Key(), salt, "skrp-aura7-v2", 32);

        String nextKid = "key-v" + (keyVersion.get() + 1);
        RoyalCryptoService.KeyBundle nextKeys = new RoyalCryptoService.KeyBundle(nextKid, nextAesKey, nextAura7Key);

        // Zero old key material
        currentKeys.close();

        currentKeys = nextKeys;
        keyVersion.incrementAndGet();
        packetCount.set(0);

        Arrays.fill(salt, (byte) 0);
        System.out.printf("[SKRP v2] Key rotation complete. New kid: %s%n", nextKid);
    }

    public String currentKid() {
        return currentKeys.kid();
    }

    public int keyVersion() {
        return keyVersion.get();
    }

    public long packetCount() {
        return packetCount.get();
    }
}

/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 */
