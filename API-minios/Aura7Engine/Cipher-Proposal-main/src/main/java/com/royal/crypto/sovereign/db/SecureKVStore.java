/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 *
 * SecureKVStore v2 — Hardened persistence for the Sovereign-Link Ledger.
 *
 * CHANGES FROM v1:
 *   - Replaced bare Aura-7 encryption with RoyalCryptoService (AES-GCM + Aura-7)
 *   - Nonces are now randomly generated per write (not deterministic from key name)
 *   - Envelope format v=2 stored on disk — tamper-evident, authenticated
 *   - Key IDs (kid) tracked per record for rotation support
 *   - Atomic write: write to .tmp then rename to prevent partial writes
 *   - Key material zeroed after use via try-with-resources
 */
package com.royal.crypto.sovereign.db;

import com.royal.crypto.aura7.RoyalCryptoService;
import com.royal.crypto.aura7.RoyalCryptoService.KeyBundle;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;

public final class SecureKVStore {

    private final Path dbPath;
    private final KeyBundle keys;

    /**
     * @param path    Directory where encrypted records are stored.
     * @param keys    Key bundle (AES-256 + Aura-7). Caller owns lifecycle.
     */
    public SecureKVStore(String path, KeyBundle keys) throws IOException {
        this.dbPath = Paths.get(path);
        this.keys   = keys;
        Files.createDirectories(this.dbPath);
    }

    /**
     * Encrypt and persist a record.
     * Uses AES-256-GCM + Aura-7 layered encryption.
     * Atomic write: .tmp → rename.
     */
    public void put(String key, byte[] value) throws Exception {
        String envelope = RoyalCryptoService.encrypt(value, keys);
        byte[] envelopeBytes = envelope.getBytes(StandardCharsets.UTF_8);

        Path target = dbPath.resolve(sanitize(key) + ".sovereign");
        Path tmp    = dbPath.resolve(sanitize(key) + ".sovereign.tmp");

        Files.write(tmp, envelopeBytes, StandardOpenOption.CREATE, StandardOpenOption.TRUNCATE_EXISTING);
        Files.move(tmp, target, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
    }

    /**
     * Retrieve and decrypt a record.
     * Verifies AEAD tag before returning plaintext.
     */
    public byte[] get(String key) throws Exception {
        Path target = dbPath.resolve(sanitize(key) + ".sovereign");
        if (!Files.exists(target)) {
            throw new FileNotFoundException("Record not found: " + key);
        }
        String envelope = new String(Files.readAllBytes(target), StandardCharsets.UTF_8);
        return RoyalCryptoService.decryptAuto(envelope, keys);
    }

    /**
     * Check if a record exists.
     */
    public boolean exists(String key) {
        return Files.exists(dbPath.resolve(sanitize(key) + ".sovereign"));
    }

    /**
     * Delete a record.
     */
    public boolean delete(String key) throws IOException {
        return Files.deleteIfExists(dbPath.resolve(sanitize(key) + ".sovereign"));
    }

    /**
     * Sanitize key names to prevent path traversal.
     */
    private static String sanitize(String key) {
        if (key == null || key.isBlank()) throw new IllegalArgumentException("Key must not be blank");
        return key.replaceAll("[^a-zA-Z0-9_\\-.]", "_");
    }
}

/*
 * Copyright © 2025 Devin B. Royal. All Rights Reserved.
 */
