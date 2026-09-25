// threatshield/src/main/java/com/devinroyal/threatshield/common/SafeMath.java
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.threatshield.common;

public final class SafeMath {
    private SafeMath() {}

    public static double clamp01(double v) {
        if (Double.isNaN(v) || Double.isInfinite(v)) return 0.0;
        return Math.max(0.0, Math.min(1.0, v));
    }

    public static double safe(double v) {
        if (Double.isNaN(v) || Double.isInfinite(v)) return 0.0;
        return v;
    }

    public static double weightedSum(double... values) {
        double sum = 0.0;
        for (double v : values) sum += safe(v);
        return sum;
    }
}
/*
 * Copyright © 2025 Devin B. Royal.
 * All Rights Reserved.
 */
