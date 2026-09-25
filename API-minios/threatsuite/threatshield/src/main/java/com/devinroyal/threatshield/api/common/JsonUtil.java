// threatshield/src/main/java/com/devinroyal/threatshield/common/JsonUtil.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.common;

import com.devinroyal.threatshield.model.Inputs;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;

import java.util.Map;

public final class JsonUtil {
    private static final ObjectMapper MAPPER = new ObjectMapper();

    private JsonUtil() {}

    public static String toJson(Object obj) {
        try {
            return MAPPER.writeValueAsString(obj);
        } catch (JsonProcessingException e) {
            throw new ValidationException("JSON serialization error: " + e.getMessage(), e);
        }
    }

    @SuppressWarnings("unchecked")
    public static Inputs parseInputs(String json) {
        if (json == null || json.isBlank()) {
            throw new ValidationException("Empty input JSON");
        }
        try {
            Map<String, Object> m = MAPPER.readValue(json, Map.class);
            return Inputs.from(m);
        } catch (Exception e) {
            throw new ValidationException("Invalid input JSON: " + e.getMessage(), e);
        }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
