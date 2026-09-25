// threatshield/src/main/java/com/devinroyal/threatshield/nlp/SentimentToxicityClassifier.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.nlp;

import com.devinroyal.threatshield.common.SafeMath;

import java.util.*;

public final class SentimentToxicityClassifier {
    private static final List<String> NEG = List.of("hate","awful","terrible","scam","fraud","bad");
    private static final List<String> POS = List.of("love","great","awesome","helpful","thank","good");
    private static final List<String> TOX = List.of("idiot","stupid","dumb","kill","trash");

    private SentimentToxicityClassifier(){}

    public static Map<String,Object> score(String text) {
        String t = (text == null ? "" : text).toLowerCase(Locale.ROOT);
        int pos = count(t, POS), neg = count(t, NEG), tox = count(t, TOX);
        int sentiment = pos - neg;
        double sentimentScore = SafeMath.clamp01(0.5 + sentiment * 0.1);
        double toxicityScore = SafeMath.clamp01(tox * 0.2);
        return Map.of("sentiment", sentimentScore, "toxicity", toxicityScore);
    }

    private static int count(String text, List<String> words) {
        int c = 0; for (String w : words) if (text.contains(w)) c++; return c;
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
