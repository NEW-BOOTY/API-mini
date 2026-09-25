/* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
package com.royal.api.engines;

import com.royal.api.core.BaseEngine;
import org.springframework.stereotype.Service;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import java.util.HashMap;
import java.util.Map;

@Service
public class GhostLinkEngine extends BaseEngine {

    private static final Logger logger = LoggerFactory.getLogger(GhostLinkEngine.class);

    public Map<String, Object> generateTrap(String apiKey) {
        if (!isValidKey(apiKey)) {
            logger.warn("Invalid API key attempt");
            throw new SecurityException("Invalid or inactive API key");
        }

        String trapId = generateInternalTraceId();
        reportUsage(apiKey, "ghost_link_trap", 1);

        if (redisTemplate != null) {
            try {
                redisTemplate.opsForValue().set("trap:" + trapId, "ACTIVE", 300);
            } catch (Exception e) {
                logger.warn("Redis trap storage failed: " + e.getMessage());
            }
        }

        String htmlSnippet = String.format(
            "<a href='/api/ghost-link/verify/%s' style='display:none;position:absolute;left:-9999px;visibility:hidden;' rel='nofollow' aria-hidden='true' tabindex='-1'>Verify</a>",
            trapId
        );

        Map<String, Object> response = new HashMap<>();
        response.put("trapId", trapId);
        response.put("snippet", htmlSnippet);
        response.put("ttl", 300);
        response.put("status", "ACTIVE");

        logger.info("Trap generated: " + trapId);
        return response;
    }

    public String verifyTrap(String trapId) {
        if (redisTemplate == null) {
            return "{\"status\":\"UNAVAILABLE\"}";
        }

        try {
            Boolean exists = redisTemplate.hasKey("trap:" + trapId);
            if (Boolean.TRUE.equals(exists)) {
                redisTemplate.delete("trap:" + trapId);
                logger.info("Trap verified: " + trapId);
                return "{\"status\":\"VERIFIED\",\"bot_detected\":true}";
            }
            return "{\"status\":\"EXPIRED\",\"bot_detected\":false}";
        } catch (Exception e) {
            logger.warn("Trap verification failed: " + e.getMessage());
            return "{\"status\":\"ERROR\"}";
        }
    }
}
