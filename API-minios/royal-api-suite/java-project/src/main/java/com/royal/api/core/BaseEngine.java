/* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
package com.royal.api.core;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.jdbc.core.JdbcTemplate;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import java.util.UUID;

/**
 * BaseEngine: Core foundation for Royal API Suite.
 */
public abstract class BaseEngine {

    private static final Logger logger = LoggerFactory.getLogger(BaseEngine.class);

    @Autowired(required = false)
    protected RedisTemplate<String, String> redisTemplate;

    @Autowired(required = false)
    protected JdbcTemplate jdbcTemplate;

    @Value("${stripe.secret-key:sk_test_placeholder}")
    protected String stripeSecretKey;

    protected void reportUsage(String apiKey, String feature, int units) {
        String traceId = generateInternalTraceId();
        logger.info("[BILLING] traceId=" + traceId + " | apiKey=" + apiKey + " | feature=" + feature + " | units=" + units);

        if (redisTemplate != null) {
            try {
                redisTemplate.opsForHash().increment("usage:counters:" + apiKey, feature, units);
            } catch (Exception e) {
                logger.warn("Redis counter failed: " + e.getMessage());
            }
        }

        if (jdbcTemplate != null) {
            try {
                jdbcTemplate.update(
                    "INSERT INTO usage_events (api_key, feature, units, trace_id, created_at) VALUES (?, ?, ?, ?, NOW())",
                    apiKey, feature, units, traceId
                );
            } catch (Exception e) {
                logger.warn("PostgreSQL insert failed: " + e.getMessage());
            }
        }
    }

    protected boolean isValidKey(String apiKey) {
        if (apiKey == null || !apiKey.startsWith("sk_royal_")) {
            return false;
        }

        if (jdbcTemplate == null) {
            logger.warn("JdbcTemplate not available - skipping DB validation");
            return true;
        }

        try {
            Integer count = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM api_keys WHERE key = ? AND active = true LIMIT 1",
                Integer.class,
                apiKey
            );
            return count != null && count > 0;
        } catch (Exception e) {
            logger.warn("Key validation failed: " + e.getMessage());
            return false;
        }
    }

    protected String generateInternalTraceId() {
        return UUID.randomUUID().toString();
    }
}
