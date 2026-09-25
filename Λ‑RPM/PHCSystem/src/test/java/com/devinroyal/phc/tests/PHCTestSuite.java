/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.tests;

import com.devinroyal.phc.core.PrimeHarmonicAnalyzer;
import com.devinroyal.phc.math.ExpressionEvaluator;
import com.devinroyal.phc.primes.PrimeToolkit;
import com.devinroyal.phc.riemann.RiemannZeta;
import com.devinroyal.phc.benchmark.ReferenceBenchmarks;
import com.devinroyal.phc.precision.HighPrecisionZeta;

public final class PHCTestSuite {
    private PHCTestSuite() {}

    public static void main(final String[] args) {
        testPrimes();
        testExpressions();
        testHarmonics();
        testZeta();
        testPhase2();
        System.out.println("PHC tests passed.");
    }

    private static void testPrimes() {
        assertTrue(PrimeToolkit.isPrime(2), "2 should be prime");
        assertTrue(PrimeToolkit.isPrime(7919), "7919 should be prime");
        assertFalse(PrimeToolkit.isPrime(1), "1 is not prime");
        assertFalse(PrimeToolkit.isPrime(100), "100 is not prime");
        assertEquals(29L, PrimeToolkit.nthPrime(10), "10th prime");
        assertEquals(25, PrimeToolkit.primeCount(100), "pi(100)");
    }

    private static void testExpressions() {
        final ExpressionEvaluator evaluator = new ExpressionEvaluator();
        assertNear(14.0, evaluator.evaluate("2 + 3 * 4"), 1e-9, "precedence");
        assertNear(20.0, evaluator.evaluate("(2 + 3) * 4"), 1e-9, "parentheses");
        assertNear(29.0, evaluator.evaluate("nthprime(10)"), 1e-9, "function nthprime");
        assertNear(1.0, evaluator.evaluate("prime(97)"), 1e-9, "function prime");
    }

    private static void testHarmonics() {
        final PrimeHarmonicAnalyzer.HarmonicReport report = new PrimeHarmonicAnalyzer().analyze(100, 1.25);
        assertEquals(25, report.primeCount, "harmonic prime count");
        assertTrue(Double.isFinite(report.signal), "signal finite");
        assertTrue(Double.isFinite(report.energy) && report.energy >= 0.0, "energy finite");
    }

    private static void testZeta() {
        assertNear(1.644884, RiemannZeta.zetaReal(2.0, 10000), 1e-3, "zeta(2) approximation");
        assertTrue(RiemannZeta.zetaCriticalLine(14.134725, 4000).abs() < 0.5, "first zero neighborhood");
    }

    private static void testPhase2() {
        assertTrue(ReferenceBenchmarks.runDefault().success(), "reference benchmarks should pass");
        assertTrue(HighPrecisionZeta.zetaIntegerS(2, 1000, 32).doubleValue() > 1.64, "high precision zeta lower bound");
    }

    private static void assertTrue(final boolean condition, final String message) {
        if (!condition) throw new AssertionError(message);
    }

    private static void assertFalse(final boolean condition, final String message) {
        if (condition) throw new AssertionError(message);
    }

    private static void assertEquals(final long expected, final long actual, final String message) {
        if (expected != actual) throw new AssertionError(message + ": expected " + expected + " but got " + actual);
    }

    private static void assertNear(final double expected, final double actual, final double tolerance, final String message) {
        if (Math.abs(expected - actual) > tolerance) {
            throw new AssertionError(message + ": expected " + expected + " but got " + actual);
        }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
