// threatshield/src/main/java/com/devinroyal/threatshield/service/RiskAggregationService.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.service;

import java.util.LinkedHashMap;
import java.util.Map;

public final class RiskAggregationService {
    private RiskAggregationService(){}

    /**
     * Policy mapping: thresholds by tier, action mapping based on risk.
     * policy: optional map with thresholds or action strings.
     */
    public static Map<String,Object> decide(Map<String,Object> meta, Map<String,Object> policy) {
        String tier = String.valueOf(meta.getOrDefault("tier","core"));
        double risk = toDouble(meta.getOrDefault("risk", 0.0));
        Map<String,Object> m = new LinkedHashMap<>();
        Map<String,Double> th = Map.of("core",0.6,"pro",0.55,"enterprise",0.5);
        double t = th.getOrDefault(tier, 0.6);

        String action = risk >= t ? "action_required" : "monitor";
        if (policy != null && policy.containsKey("override_action")) {
            action = String.valueOf(policy.get("override_action"));
        }
        m.put("action", action);
        m.put("threshold", t);
        m.put("risk", risk);
        m.put("tier", tier);
        return m;
    }

    private static double toDouble(Object o) {
        try { return Double.parseDouble(String.valueOf(o)); } catch (Exception e) { return 0.0; }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
