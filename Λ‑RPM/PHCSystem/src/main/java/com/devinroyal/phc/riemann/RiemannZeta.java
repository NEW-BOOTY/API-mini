/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.riemann;

import com.devinroyal.phc.math.Complex;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;

public final class RiemannZeta {
    private RiemannZeta() {}

    public static double zetaReal(final double s, final int terms) {
        if (!Double.isFinite(s)) throw new IllegalArgumentException("s must be finite.");
        if (s <= 1.0) throw new IllegalArgumentException("Real zeta series requires s > 1.");
        if (terms < 1) throw new IllegalArgumentException("terms must be positive.");
        double sum = 0.0;
        double compensation = 0.0;
        for (int n = 1; n <= terms; n++) {
            final double y = Math.pow(n, -s) - compensation;
            final double t = sum + y;
            compensation = (t - sum) - y;
            sum = t;
        }
        return sum;
    }

    public static Complex zetaCriticalLine(final double t, final int terms) {
        if (!Double.isFinite(t)) throw new IllegalArgumentException("t must be finite.");
        if (terms < 10) throw new IllegalArgumentException("terms must be at least 10.");
        final Complex s = new Complex(0.5, t);
        Complex eta = Complex.ZERO;
        for (int n = 1; n <= terms; n++) {
            final double sign = (n % 2 == 0) ? -1.0 : 1.0;
            final Complex term = new Complex(n, 0.0).pow(s.negate()).scale(sign);
            eta = eta.add(term);
        }
        final Complex denominator = Complex.ONE.subtract(new Complex(2.0, 0.0).pow(Complex.ONE.subtract(s)));
        return eta.divide(denominator);
    }

    public static List<ZeroCandidate> scanCriticalLine(final double start, final double end, final double step, final int terms, final int maxResults) {
        if (!Double.isFinite(start) || !Double.isFinite(end) || !Double.isFinite(step)) {
            throw new IllegalArgumentException("Scan range must be finite.");
        }
        if (end <= start || step <= 0.0) throw new IllegalArgumentException("Invalid scan range.");
        if (maxResults <= 0) throw new IllegalArgumentException("maxResults must be positive.");
        final List<ZeroCandidate> candidates = new ArrayList<>();
        double previousT = start;
        double previousAbs = zetaCriticalLine(previousT, terms).abs();
        double currentT = start + step;
        double currentAbs = zetaCriticalLine(currentT, terms).abs();
        for (double nextT = start + 2.0 * step; nextT <= end; nextT += step) {
            final double nextAbs = zetaCriticalLine(nextT, terms).abs();
            if (currentAbs <= previousAbs && currentAbs <= nextAbs) {
                final ZeroCandidate refined = refineMinimum(currentT - step, currentT + step, terms, 32);
                candidates.add(refined);
            }
            previousT = currentT;
            previousAbs = currentAbs;
            currentT = nextT;
            currentAbs = nextAbs;
        }
        candidates.sort(Comparator.comparingDouble(z -> z.magnitude));
        return candidates.size() <= maxResults ? candidates : new ArrayList<>(candidates.subList(0, maxResults));
    }

    private static ZeroCandidate refineMinimum(double left, double right, final int terms, final int iterations) {
        final double phi = (1.0 + Math.sqrt(5.0)) / 2.0;
        for (int i = 0; i < iterations; i++) {
            final double c = right - (right - left) / phi;
            final double d = left + (right - left) / phi;
            if (zetaCriticalLine(c, terms).abs() < zetaCriticalLine(d, terms).abs()) right = d;
            else left = c;
        }
        final double t = (left + right) / 2.0;
        final Complex value = zetaCriticalLine(t, terms);
        return new ZeroCandidate(t, value.abs(), value);
    }

    public static final class ZeroCandidate {
        public final double t;
        public final double magnitude;
        public final Complex value;

        public ZeroCandidate(final double t, final double magnitude, final Complex value) {
            this.t = t;
            this.magnitude = magnitude;
            this.value = value;
        }

        public String toJson() {
            return String.format(Locale.ROOT,
                    "{\"t\":%.12f,\"magnitude\":%.12e,\"real\":%.12e,\"imaginary\":%.12e}",
                    t, magnitude, value.real(), value.imaginary());
        }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
