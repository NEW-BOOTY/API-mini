/* Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering */
package com.royal.api.engines;

import com.royal.api.core.BaseEngine;
import org.springframework.stereotype.Service;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import java.util.HashMap;
import java.util.Map;
import java.util.regex.Pattern;

@Service
public class ContextCutterEngine extends BaseEngine {

    private static final Logger logger = LoggerFactory.getLogger(ContextCutterEngine.class);
    private static final Pattern HTML_TAGS = Pattern.compile("<[^>]*>");
    private static final Pattern MULTI_SPACE = Pattern.compile("\\s+");

    public Map<String, Object> optimize(String apiKey, String rawContent) {
        if (!isValidKey(apiKey)) {
            throw new SecurityException("Invalid or inactive API key");
        }

        int beforeLength = rawContent.length();
        String cleaned = HTML_TAGS.matcher(rawContent).replaceAll(" ");
        cleaned = MULTI_SPACE.matcher(cleaned).replaceAll(" ").trim();

        int afterLength = cleaned.length();
        int savedChars = beforeLength - afterLength;
        int billingUnits = Math.max(1, savedChars / 100);

        reportUsage(apiKey, "context_cutter_chars", billingUnits);

        Map<String, Object> response = new HashMap<>();
        response.put("original_length", beforeLength);
        response.put("optimized_length", afterLength);
        response.put("characters_saved", savedChars);
        response.put("billing_units", billingUnits);
        response.put("optimized_content", cleaned);

        logger.info(String.format("Content optimized: %d → %d chars", beforeLength, afterLength));
        return response;
    }
}
