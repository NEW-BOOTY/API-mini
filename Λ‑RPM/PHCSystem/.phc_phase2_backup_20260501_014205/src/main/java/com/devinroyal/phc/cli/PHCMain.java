/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.cli;

import com.devinroyal.phc.core.PrimeHarmonicAnalyzer;
import com.devinroyal.phc.math.ExpressionEvaluator;
import com.devinroyal.phc.primes.PrimeToolkit;
import com.devinroyal.phc.riemann.RiemannZeta;
import com.devinroyal.phc.visual.PHCVisualizer;
import java.util.List;
import java.util.Locale;

public final class PHCMain {
    private PHCMain() {}

    public static void main(final String[] args) {
        try {
            final int exit = run(args);
            if (exit != 0) System.exit(exit);
        } catch (final Exception ex) {
            System.err.println("PHC error: " + ex.getMessage());
            System.exit(1);
        }
    }

    private static int run(final String[] args) {
        if (args.length == 0 || "help".equals(args[0]) || "--help".equals(args[0])) {
            printHelp();
            return 0;
        }
        switch (args[0]) {
            case "eval":
                require(args, 2, "eval requires an expression.");
                System.out.printf(Locale.ROOT, "%.12f%n", new ExpressionEvaluator().evaluate(join(args, 1)));
                return 0;
            case "prime":
                require(args, 2, "prime requires a number.");
                final long n = Long.parseLong(args[1]);
                System.out.println(PrimeToolkit.isPrime(n));
                return 0;
            case "sieve":
                require(args, 2, "sieve requires a limit.");
                System.out.println(PrimeToolkit.sieve(Integer.parseInt(args[1])));
                return 0;
            case "nthprime":
                require(args, 2, "nthprime requires n.");
                System.out.println(PrimeToolkit.nthPrime(Integer.parseInt(args[1])));
                return 0;
            case "harmonics":
                require(args, 3, "harmonics requires <limit> <t>.");
                final PrimeHarmonicAnalyzer.HarmonicReport report = new PrimeHarmonicAnalyzer()
                        .analyze(Integer.parseInt(args[1]), Double.parseDouble(args[2]));
                System.out.println(report.toJson());
                return 0;
            case "zeta":
                require(args, 3, "zeta requires <t> <terms> for s=0.5+it.");
                System.out.println(RiemannZeta.zetaCriticalLine(Double.parseDouble(args[1]), Integer.parseInt(args[2])));
                return 0;
            case "zeros":
                require(args, 6, "zeros requires <start> <end> <step> <terms> <maxResults>.");
                final List<RiemannZeta.ZeroCandidate> candidates = RiemannZeta.scanCriticalLine(
                        Double.parseDouble(args[1]), Double.parseDouble(args[2]), Double.parseDouble(args[3]),
                        Integer.parseInt(args[4]), Integer.parseInt(args[5]));
                System.out.println("[");
                for (int i = 0; i < candidates.size(); i++) {
                    System.out.print("  " + candidates.get(i).toJson());
                    System.out.println(i + 1 == candidates.size() ? "" : ",");
                }
                System.out.println("]");
                return 0;
            case "visualize":
                PHCVisualizer.launch();
                return 0;
            default:
                throw new IllegalArgumentException("Unknown command: " + args[0]);
        }
    }

    private static void printHelp() {
        System.out.println("PHCSystem — Prime Harmonics Calculus Research Toolkit");
        System.out.println("Commands:");
        System.out.println("  eval <expression>                  Evaluate math expression/functions");
        System.out.println("  prime <n>                          Test primality");
        System.out.println("  sieve <limit>                      List primes <= limit");
        System.out.println("  nthprime <n>                       Return nth prime");
        System.out.println("  harmonics <limit> <t>              Prime harmonic signal report");
        System.out.println("  zeta <t> <terms>                   Approximate zeta(0.5 + i t)");
        System.out.println("  zeros <start> <end> <step> <terms> <maxResults>");
        System.out.println("  visualize                          Launch Swing visualizer");
        System.out.println("Expression functions: sin, cos, tan, sqrt, log, abs, prime, pi_count, nthprime, zeta");
    }

    private static void require(final String[] args, final int minimum, final String message) {
        if (args.length < minimum) throw new IllegalArgumentException(message);
    }

    private static String join(final String[] args, final int start) {
        final StringBuilder builder = new StringBuilder();
        for (int i = start; i < args.length; i++) {
            if (i > start) builder.append(' ');
            builder.append(args[i]);
        }
        return builder.toString();
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
