/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.benchmark;

import com.devinroyal.phc.precision.HighPrecisionZeta;
import com.devinroyal.phc.primes.PrimeToolkit;
import com.devinroyal.phc.riemann.RiemannZeta;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public final class ReferenceBenchmarks {
    private ReferenceBenchmarks() {}

    public static BenchmarkReport runDefault() {
        final List<Check> checks = new ArrayList<>();
        checks.add(checkLong("pi(10)", 4, PrimeToolkit.primeCount(10), 0));
        checks.add(checkLong("pi(100)", 25, PrimeToolkit.primeCount(100), 0));
        checks.add(checkLong("pi(1000)", 168, PrimeToolkit.primeCount(1000), 0));
        checks.add(checkLong("pi(10000)", 1229, PrimeToolkit.primeCount(10000), 0));
        checks.add(checkLong("nthprime(1000)", 7919, PrimeToolkit.nthPrime(1000), 0));
        checks.add(checkDouble("zeta(2)", Math.PI * Math.PI / 6.0, RiemannZeta.zetaReal(2.0, 50_000), 2.1e-5));
        checks.add(checkDouble("zeta(4)", Math.pow(Math.PI, 4.0) / 90.0, RiemannZeta.zetaReal(4.0, 20_000), 1.0e-10));
        final BigDecimal zeta2High = HighPrecisionZeta.zetaIntegerS(2, 5_000, 50);
        checks.add(checkDouble("high_precision_zeta(2)", Math.PI * Math.PI / 6.0, zeta2High.doubleValue(), 2.1e-5));
        final double[] zeroTs = {14.134725141734693, 21.022039638771556, 25.010857580145688};
        for (double t : zeroTs) {
            checks.add(checkDouble(String.format(Locale.ROOT, "|zeta(0.5+i%.6f)|", t), 0.0, RiemannZeta.zetaCriticalLine(t, 6_000).abs(), 0.45));
        }
        return new BenchmarkReport(checks);
    }

    private static Check checkLong(final String name, final long expected, final long actual, final long tolerance) {
        final boolean pass = Math.abs(actual - expected) <= tolerance;
        return new Check(name, Long.toString(expected), Long.toString(actual), Long.toString(tolerance), pass);
    }

    private static Check checkDouble(final String name, final double expected, final double actual, final double tolerance) {
        final boolean pass = Math.abs(actual - expected) <= tolerance;
        return new Check(name, String.format(Locale.ROOT, "%.15g", expected), String.format(Locale.ROOT, "%.15g", actual), String.format(Locale.ROOT, "%.3e", tolerance), pass);
    }

    public static final class BenchmarkReport {
        public final List<Check> checks;
        public final int passed;
        public final int failed;

        public BenchmarkReport(final List<Check> checks) {
            this.checks = List.copyOf(checks);
            int p = 0;
            for (Check c : checks) if (c.pass) p++;
            this.passed = p;
            this.failed = checks.size() - p;
        }

        public boolean success() { return failed == 0; }

        public String toText() {
            final StringBuilder b = new StringBuilder();
            b.append("PHC reference benchmark report\n");
            for (Check c : checks) {
                b.append(String.format(Locale.ROOT, "%s %-32s expected=%s actual=%s tolerance=%s%n", c.pass ? "PASS" : "FAIL", c.name, c.expected, c.actual, c.tolerance));
            }
            b.append(String.format(Locale.ROOT, "Summary: passed=%d failed=%d%n", passed, failed));
            return b.toString();
        }

        public String toJson() {
            final StringBuilder b = new StringBuilder("{\"passed\":" + passed + ",\"failed\":" + failed + ",\"checks\":[");
            for (int i = 0; i < checks.size(); i++) {
                if (i > 0) b.append(',');
                b.append(checks.get(i).toJson());
            }
            return b.append("]}").toString();
        }
    }

    public static final class Check {
        public final String name;
        public final String expected;
        public final String actual;
        public final String tolerance;
        public final boolean pass;

        public Check(final String name, final String expected, final String actual, final String tolerance, final boolean pass) {
            this.name = name;
            this.expected = expected;
            this.actual = actual;
            this.tolerance = tolerance;
            this.pass = pass;
        }

        public String toJson() {
            return "{\"name\":\"" + escape(name) + "\",\"expected\":\"" + escape(expected) + "\",\"actual\":\"" + escape(actual) + "\",\"tolerance\":\"" + escape(tolerance) + "\",\"pass\":" + pass + "}";
        }

        private static String escape(final String value) {
            return value.replace("\\", "\\\\").replace("\"", "\\\"");
        }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
