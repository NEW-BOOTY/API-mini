/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.precision;

import java.math.BigDecimal;
import java.math.MathContext;
import java.math.RoundingMode;

public final class HighPrecisionZeta {
    private HighPrecisionZeta() {}

    public static BigDecimal zetaIntegerS(final int s, final int terms, final int precision) {
        if (s <= 1) throw new IllegalArgumentException("s must be > 1 for direct high-precision real zeta.");
        if (terms < 1) throw new IllegalArgumentException("terms must be positive.");
        if (precision < 16 || precision > 256) throw new IllegalArgumentException("precision must be between 16 and 256 decimal digits.");
        final MathContext mc = new MathContext(precision, RoundingMode.HALF_EVEN);
        BigDecimal sum = BigDecimal.ZERO;
        for (int n = 1; n <= terms; n++) {
            BigDecimal denominator = BigDecimal.valueOf(n).pow(s, mc);
            sum = sum.add(BigDecimal.ONE.divide(denominator, mc), mc);
        }
        return sum;
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
