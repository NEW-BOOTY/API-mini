// threatshield/src/main/java/com/devinroyal/threatshield/nlp/PhishClassifier.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.nlp;

import com.devinroyal.threatshield.common.SafeMath;

import java.util.*;

public final class PhishClassifier {
    private static final List<String> PHISH_KEYWORDS = List.of("verify your account", "urgent", "password", "login", "reset", "click here");
    private static final List<String> SUSPICIOUS_TLDS = List.of(".ru",".tk",".cn",".ml");
    private static final List<String> BRAND_TERMS = List.of("java1kind","threatshield","yourbrand");

    private PhishClassifier(){}

    public static Map<String,Object> score(String text) {
        String t = (text == null ? "" : text).toLowerCase(Locale.ROOT);
        int kwHits = hits(t, PHISH_KEYWORDS);
        int brandHits = hits(t, BRAND_TERMS);
        int urlHits = hits(t, SUSPICIOUS_TLDS);
        double raw = 0.15*kwHits + 0.25*urlHits + 0.2*brandHits;
        double score = SafeMath.clamp01(raw);
        String label = score >= 0.6 ? "phishing" : "benign";
        return Map.of("phish_score", score, "label", label, "kw_hits", kwHits, "url_hits", urlHits, "brand_hits", brandHits);
    }

    private static int hits(String text, List<String> needles) {
        int count = 0;
        for (String n : needles) if (text.contains(n)) count++;
        return count;
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
