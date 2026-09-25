// threatshield/src/main/java/com/devinroyal/threatshield/uba/SequenceAnomalyDetector.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.uba;

import com.devinroyal.threatshield.common.SafeMath;

import java.util.List;
import java.util.Map;

public final class SequenceAnomalyDetector {
    private SequenceAnomalyDetector(){}

    /**
     * events: list of maps with ip_reputation [0..1], device_id_match [0..1]
     */
    public static Map<String,Object> score(List<Map<String,Object>> events) {
        if (events == null || events.isEmpty()) {
            return Map.of("score", 0.0, "label", "normal");
        }
        double irregular = 0.0;
        for (Map<String,Object> e : events) {
            double match = toDouble(e.getOrDefault("device_id_match", 1.0));
            double ipre = toDouble(e.getOrDefault("ip_reputation", 0.0));
            irregular += (1.0 - match) * 0.4;
            irregular += ipre * 0.3;
        }
        double score = SafeMath.clamp01(irregular / events.size());
        String label = score >= 0.65 ? "anomalous" : "normal";
        return Map.of("score", score, "label", label);
    }

    private static double toDouble(Object o) {
        if (o == null) return 0.0;
        try { return Double.parseDouble(String.valueOf(o)); }
        catch (Exception e) { return 0.0; }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
