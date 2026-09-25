// threatshield/src/main/java/com/devinroyal/threatshield/nlp/ImpersonationDetector.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.nlp;

import com.devinroyal.threatshield.common.SafeMath;

import java.util.List;
import java.util.Locale;
import java.util.Map;

public final class ImpersonationDetector {
    private ImpersonationDetector(){}

    public static Map<String,Object> score(String handle, List<String> aliases) {
        String h = (handle == null ? "" : handle).toLowerCase(Locale.ROOT);
        List<String> al = (aliases == null || aliases.isEmpty()) ? List.of("java1kind","threatshield","yourbrand") : aliases;
        int minEd = Integer.MAX_VALUE;
        for (String a : al) {
            int ed = editDistance(h, a.toLowerCase(Locale.ROOT));
            minEd = Math.min(minEd, ed);
        }
        double sim = SafeMath.clamp01(1.0 - (minEd / (double) Math.max(h.length(), 1)));
        String label = sim >= 0.7 ? "impersonation_suspected" : "benign";
        return Map.of("impersonation_score", sim, "label", label, "handle", h);
    }

    // Levenshtein distance
    private static int editDistance(String a, String b) {
        int[][] dp = new int[a.length()+1][b.length()+1];
        for (int i=0;i<=a.length();i++) dp[i][0]=i;
        for (int j=0;j<=b.length();j++) dp[0][j]=j;
        for (int i=1;i<=a.length();i++)
            for (int j=1;j<=b.length();j++)
                dp[i][j] = Math.min(Math.min(dp[i-1][j]+1, dp[i][j-1]+1),
                        dp[i-1][j-1] + (a.charAt(i-1)==b.charAt(j-1)?0:1));
        return dp[a.length()][b.length()];
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
