// threatshield/src/main/java/com/devinroyal/threatshield/nlp/UrlReputationAnalyzer.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.nlp;

import com.devinroyal.threatshield.common.SafeMath;

import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public final class UrlReputationAnalyzer {
    private static final List<String> BAD_HOSTS = List.of("bit.ly","tinyurl.com","drive.google.com","dropbox.com");
    private static final List<String> LOOKALIKES = List.of("paypa1.com","microsof7.com","g00gle.com");
    private static final Pattern URL = Pattern.compile("https?://[^\\s]+", Pattern.CASE_INSENSITIVE);

    private UrlReputationAnalyzer(){}

    public static Map<String,Object> score(String text) {
        String t = (text == null ? "" : text);
        List<String> urls = extract(t);
        int repHits = hits(urls, BAD_HOSTS);
        int lookHits = hits(urls, LOOKALIKES);
        double score = SafeMath.clamp01(0.3*repHits + 0.5*lookHits + 0.1*urls.size());
        String label = score >= 0.6 ? "risky_url" : "benign_url";
        return Map.of("urls", urls, "reputation_score", score, "lookalike_hits", lookHits, "rep_hits", repHits, "label", label);
    }

    private static List<String> extract(String text) {
        List<String> out = new ArrayList<>();
        Matcher m = URL.matcher(text);
        while (m.find()) out.add(m.group());
        return out;
    }

    private static int hits(List<String> urls, List<String> needles) {
        int c=0; for (String u : urls) for (String n : needles) if (u.toLowerCase(Locale.ROOT).contains(n)) c++; return c;
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
