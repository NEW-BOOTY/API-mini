// threatshield/src/main/java/com/devinroyal/threatshield/uba/IsolationAnomalyDetector.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.uba;

import com.devinroyal.threatshield.common.SafeMath;

import java.util.Locale;
import java.util.Map;

public final class IsolationAnomalyDetector {
    private IsolationAnomalyDetector(){}

    /**
     * features: {geo_velocity: double km/h, device_entropy: double [0..1], mfa_anomaly: 0/1}
     */
    public static Map<String,Object> score(Map<String,Object> features) {
        double gv = toDouble(features.get("geo_velocity"));
        double de = toDouble(features.get("device_entropy"));
        double mfa = toDouble(features.get("mfa_anomaly"));
        double raw = 0.002*gv + 0.3*de + 0.4*mfa;
        double score = SafeMath.clamp01(raw);
        String label = score >= 0.7 ? "anomalous" : "normal";
        return Map.of("score", score, "label", label, "features", features);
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
