// threatshield/src/main/java/com/devinroyal/threatshield/model/Inputs.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.model;

import com.devinroyal.threatshield.common.ValidationException;

import java.util.*;

public record Inputs(
        String text,
        String handle,
        List<String> brandAliases,
        Map<String, Object> sessionFeatures,
        List<Map<String, Object>> sessionEvents,
        Map<String, Object> mediaMeta,
        Map<String, Object> cryptoConfig,
        String cryptoOp,
        String cryptoData,
        String tier,
        Map<String, Object> policy
) {
    public static Inputs from(Map<String, Object> m) {
        String text = (String) m.getOrDefault("text", "");
        String handle = (String) m.getOrDefault("handle", "");
        List<String> aliases = castStringList(m.get("aliases"), List.of("java1kind","threatshield","yourbrand"));
        Map<String,Object> sessFeat = castMap(m.get("sessionFeatures"));
        List<Map<String,Object>> sessEvents = castListOfMap(m.get("sessionEvents"));
        Map<String,Object> media = castMap(m.get("mediaMeta"));
        Map<String,Object> cryptoConf = castMap(m.get("cryptoConfig"));
        String cryptoOp = (String) m.getOrDefault("cryptoOp","kem");
        String cryptoData = (String) m.getOrDefault("cryptoData","");
        String tier = (String) m.getOrDefault("tier","core");
        Map<String,Object> policy = castMap(m.get("policy"));
        return new Inputs(text, handle, aliases, sessFeat, sessEvents, media, cryptoConf, cryptoOp, cryptoData, tier, policy);
    }

    private static Map<String,Object> castMap(Object o) {
        if (o == null) return new LinkedHashMap<>();
        if (o instanceof Map<?,?> mm) {
            Map<String,Object> out = new LinkedHashMap<>();
            for (var e : mm.entrySet()) out.put(String.valueOf(e.getKey()), e.getValue());
            return out;
        }
        throw new ValidationException("Expected object map, got: " + o.getClass().getName());
    }

    private static List<Map<String,Object>> castListOfMap(Object o) {
        if (o == null) return new ArrayList<>();
        if (o instanceof List<?> lst) {
            List<Map<String,Object>> out = new ArrayList<>();
            for (Object el : lst) out.add(castMap(el));
            return out;
        }
        throw new ValidationException("Expected list of maps");
    }

    @SuppressWarnings("unchecked")
    private static List<String> castStringList(Object o, List<String> def) {
        if (o == null) return def;
        if (o instanceof List<?> lst) {
            List<String> out = new ArrayList<>();
            for (Object el : lst) out.add(String.valueOf(el));
            return out;
        }
        throw new ValidationException("Expected list of strings");
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
