// threatshield/src/main/java/com/devinroyal/threatshield/deepfake/DeepfakeFusionService.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.deepfake;

import com.devinroyal.threatshield.common.SafeMath;

import java.util.Map;

public final class DeepfakeFusionService {
    private DeepfakeFusionService(){}

    /**
     * mediaMeta keys: compression_level(int), av_desync_ms(int), watermark_valid(boolean), hash_ok(boolean), threshold(double)
     * Returns weighted fusion of CNN/Transformer/Provenance-like scores.
     */
    public static Map<String,Object> score(Map<String,Object> meta) {
        int comp = toInt(meta.getOrDefault("compression_level", 0));
        int desync = toInt(meta.getOrDefault("av_desync_ms", 0));
        boolean wm = toBool(meta.getOrDefault("watermark_valid", true));
        boolean hash = toBool(meta.getOrDefault("hash_ok", true));
        double threshold = toDouble(meta.getOrDefault("threshold", 0.7));

        double cnn = comp > 7 ? 0.3 : 0.1;
        double tx = Math.min(1.0, desync / 1000.0);
        double prov = (!wm || !hash) ? 0.5 : 0.0;

        double raw = 0.5*cnn + 0.6*tx + 0.7*prov;
        double score = SafeMath.clamp01(raw);
        String label = score >= threshold ? "deepfake_suspected" : "authentic_likely";

        return Map.of("score", score, "label", label, "parts", Map.of("cnn", cnn, "transformer", tx, "provenance", prov));
    }

    private static int toInt(Object o) { try { return Integer.parseInt(String.valueOf(o)); } catch (Exception e) { return 0; } }
    private static double toDouble(Object o) { try { return Double.parseDouble(String.valueOf(o)); } catch (Exception e) { return 0.0; } }
    private static boolean toBool(Object o) { return Boolean.parseBoolean(String.valueOf(o)); }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
