/* * Copyright © Devin B. Royal. * All Rights Reserved. | Status: Active Engineering */
package com.royal.api.engines;

import com.royal.api.core.BaseEngine;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.security.MessageDigest;
import java.util.Base64;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;

@Service
public class NanoCertEngine extends BaseEngine {

    private static final Logger logger = LoggerFactory.getLogger(NanoCertEngine.class);
    private static final String ALGORITHM = "HmacSHA256";

    @Value("${nano.master.secret:change-me-in-production}")
    private String masterSecret;

    /**
     * ISSUANCE: Generates a cryptographic seal and persists it to PostgreSQL.
     */
    public Map<String, Object> generateSeal(String apiKey, String data) throws Exception {
        if (!isValidKey(apiKey)) {
            throw new SecurityException("Invalid or inactive API key");
        }

        String sealSignature = calculateHmac(data);
        String sealId = UUID.randomUUID().toString();
        long timestamp = System.currentTimeMillis();

        // Usage Telemetry
        reportUsage(apiKey, "nano_cert_seal", 1);

        // Persistence Layer
        if (jdbcTemplate != null) {
            try {
                jdbcTemplate.update(
                    "INSERT INTO nano_certs (seal_id, api_key, seal_signature, created_at, expires_at) " +
                    "VALUES (?, ?, ?, NOW(), NOW() + INTERVAL '24 hours')",
                    sealId, apiKey, sealSignature
                );
            } catch (Exception e) {
                logger.warn("Nano-cert persistence failed: " + e.getMessage());
            }
        }

        Map<String, Object> response = new HashMap<>();
        response.put("sealId", sealId);
        response.put("signature", sealSignature);
        response.put("timestamp", timestamp);
        response.put("algorithm", ALGORITHM);
        response.put("expiresIn", "24h");
        response.put("status", "ISSUED");

        logger.info("Seal issued: " + sealId);
        return response;
    }

    /**
     * VERIFICATION: Validates a provided signature against the master secret.
     * This was the missing link causing your Maven build failure.
     */
    public boolean verifySeal(String data, String providedSignature) {
        try {
            String expectedSignature = calculateHmac(data);
            
            // Constant-time comparison to prevent side-channel/timing attacks
            return MessageDigest.isEqual(
                expectedSignature.getBytes(), 
                providedSignature.getBytes()
            );
        } catch (Exception e) {
            logger.error("Verification engine failure: " + e.getMessage());
            return false;
        }
    }

    /**
     * Internal Cryptographic Primitive
     */
    private String calculateHmac(String data) throws Exception {
        Mac hmac = Mac.getInstance(ALGORITHM);
        SecretKeySpec keySpec = new SecretKeySpec(masterSecret.getBytes(), ALGORITHM);
        hmac.init(keySpec);
        byte[] rawHmac = hmac.doFinal(data.getBytes());
        return Base64.getEncoder().encodeToString(rawHmac);
    }
}