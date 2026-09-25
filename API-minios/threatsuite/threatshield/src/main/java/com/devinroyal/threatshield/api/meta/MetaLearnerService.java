// threatshield/src/main/java/com/devinroyal/threatshield/meta/MetaLearnerService.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.meta;

import com.devinroyal.threatshield.common.SafeMath;

import java.util.LinkedHashMap;
import java.util.Map;

public final class MetaLearnerService {
    private MetaLearnerService(){}

    /**
     * Stacking-like weighted combination with simple calibration.
     * Inputs: scores map with phish, impersonation, uba, deepfake, provenance.
     */
    public static Map<String,Object> combine(Map<String,Double> scores, String tier) {
        Map<String,Double> w = Map.of("phish",0.25,"impersonation",0.2,"uba",0.25,"deepfake",0.2,"provenance",0.1);
        double raw = 0.0;
        for (var e : w.entrySet()) raw += e.getValue() * scores.getOrDefault(e.getKey(), 0.0);
        double calibrated = SafeMath.clamp01(0.1 + 0.9*raw);

        Map<String,Object> out = new LinkedHashMap<>();
        out.put("risk", calibrated);
        out.put("tier", tier == null ? "core" : tier);
        return out;
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
