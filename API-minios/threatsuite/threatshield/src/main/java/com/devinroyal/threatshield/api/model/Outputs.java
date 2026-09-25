// threatshield/src/main/java/com/devinroyal/threatshield/model/Outputs.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.model;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;

public final class Outputs {
    private final Map<String,Object> m;
    private Outputs(Map<String,Object> m) { this.m = m; }
    public Map<String,Object> asMap() { return m; }

    public static final class Builder {
        private final Map<String,Object> map = new LinkedHashMap<>();
        private final Map<String,Double> scores = new LinkedHashMap<>();

        private Builder() {
            map.put("ts", Instant.now().toString());
        }

        public static Builder create() { return new Builder(); }

        public void withNlp(Map<String,Object> phish, Map<String,Object> sentTox, Map<String,Object> imp, Map<String,Object> url) {
            map.put("nlp", Map.of("phish", phish, "sentiment_toxicity", sentTox, "impersonation", imp, "urlrep", url));
            scores.put("phish", (Double) phish.getOrDefault("phish_score", 0.0));
            scores.put("impersonation", (Double) imp.getOrDefault("impersonation_score", 0.0));
        }

        public void withUba(Map<String,Object> iso, Map<String,Object> seq) {
            map.put("uba", Map.of("isolation", iso, "sequence", seq));
            scores.put("uba", (Double) iso.getOrDefault("score", 0.0) * 0.5 + (Double) seq.getOrDefault("score", 0.0) * 0.5);
        }

        public void withMedia(Map<String,Object> deepfake, Map<String,Object> provenance) {
            map.put("media", Map.of("deepfake", deepfake, "provenance", provenance));
            scores.put("deepfake", (Double) deepfake.getOrDefault("score", 0.0));
            scores.put("provenance", 1.0 - (Double) provenance.getOrDefault("authenticity", 1.0));
        }

        public void withCrypto(Map<String,Object> crypto) { map.put("crypto", crypto); }

        public void withRisk(Map<String,Object> meta, Map<String,Object> decision) {
            map.put("risk", Map.of("meta", meta, "decision", decision));
        }

        public Map<String,Double> buildScoreMap() { return new LinkedHashMap<>(scores); }

        public Outputs build() { return new Outputs(map); }
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
