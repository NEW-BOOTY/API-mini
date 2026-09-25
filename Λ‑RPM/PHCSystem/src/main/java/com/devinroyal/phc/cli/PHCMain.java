/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.cli;

import com.devinroyal.phc.benchmark.ReferenceBenchmarks;
import com.devinroyal.phc.core.PrimeHarmonicAnalyzer;
import com.devinroyal.phc.export.DataExporters;
import com.devinroyal.phc.math.ExpressionEvaluator;
import com.devinroyal.phc.precision.HighPrecisionZeta;
import com.devinroyal.phc.primes.PrimeToolkit;
import com.devinroyal.phc.riemann.RiemannZeta;
import com.devinroyal.phc.visual.PHCVisualizer;
import com.devinroyal.phc.visual.WebGLExporter;
import java.io.IOException;
import java.math.BigDecimal;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

public final class PHCMain {
    private static final String VERSION = "PHCSystem Phase 2 Enterprise Research Toolkit 2.0.0";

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

    private static int run(final String[] rawArgs) throws IOException {
        final Args args = Args.parse(rawArgs);
        if (args.command == null || args.has("help") || "help".equals(args.command)) {
            printHelp();
            return 0;
        }
        if (args.has("version") || "version".equals(args.command)) {
            System.out.println(VERSION);
            return 0;
        }
        final String command = normalizeCommand(args.command);
        switch (command) {
            case "eval": {
                final String expression = args.remainingJoined();
                if (expression.isBlank()) throw new IllegalArgumentException("eval requires an expression.");
                System.out.printf(Locale.ROOT, "%.12f%n", new ExpressionEvaluator().evaluate(expression));
                return 0;
            }
            case "prime": {
                final long n = args.longAt(0, "prime requires <n>.");
                System.out.println(PrimeToolkit.isPrime(n));
                return 0;
            }
            case "sieve": {
                final int limit = args.intAt(0, "sieve requires <limit>.");
                System.out.println(PrimeToolkit.sieve(limit));
                return 0;
            }
            case "nthprime": {
                final int n = args.intAt(0, "nthprime requires <n>.");
                System.out.println(PrimeToolkit.nthPrime(n));
                return 0;
            }
            case "harmonics": {
                final int limit = args.intAt(0, "harmonics requires <limit> <t>.");
                final double t = args.doubleAt(1, "harmonics requires <limit> <t>.");
                final PrimeHarmonicAnalyzer.HarmonicReport report = new PrimeHarmonicAnalyzer().analyze(limit, t);
                System.out.println(report.toJson());
                return 0;
            }
            case "zeta": {
                final double t = args.doubleAt(0, "zeta requires <t> <terms> for s=0.5+it.");
                final int terms = args.intAt(1, "zeta requires <t> <terms> for s=0.5+it.");
                System.out.println(RiemannZeta.zetaCriticalLine(t, terms));
                return 0;
            }
            case "zeta-real": {
                final int s = args.intAt(0, "zeta-real requires <integer-s> <terms> [--precision N].");
                final int terms = args.intAt(1, "zeta-real requires <integer-s> <terms> [--precision N].");
                final int precision = args.intOption("precision", 50);
                final BigDecimal value = HighPrecisionZeta.zetaIntegerS(s, terms, precision);
                System.out.println(value.toPlainString());
                return 0;
            }
            case "zeros": {
                final List<RiemannZeta.ZeroCandidate> candidates = RiemannZeta.scanCriticalLine(
                        args.doubleAt(0, "zeros requires <start> <end> <step> <terms> <maxResults>."),
                        args.doubleAt(1, "zeros requires <start> <end> <step> <terms> <maxResults>."),
                        args.doubleAt(2, "zeros requires <start> <end> <step> <terms> <maxResults>."),
                        args.intAt(3, "zeros requires <start> <end> <step> <terms> <maxResults>."),
                        args.intAt(4, "zeros requires <start> <end> <step> <terms> <maxResults>."));
                final String out = args.option("out", "");
                final String format = args.option("format", args.has("csv") ? "csv" : "json");
                if (!out.isBlank()) {
                    DataExporters.exportZeros(Path.of(out), candidates, format);
                    System.out.println("Exported zeros to " + out);
                } else {
                    printZeroJson(candidates);
                }
                return 0;
            }
            case "export": {
                final String dataset = args.stringAt(0, "export requires dataset: harmonics or zeros.");
                final String format = args.option("format", args.has("csv") ? "csv" : args.has("json") ? "json" : "csv");
                final Path out = Path.of(args.option("out", defaultExportName(dataset, format)));
                if ("harmonics".equals(dataset)) {
                    DataExporters.exportHarmonics(out,
                            args.intOption("limit", 250),
                            args.doubleOption("start", 0.0),
                            args.doubleOption("end", 80.0),
                            args.doubleOption("step", 0.1),
                            format);
                    System.out.println("Exported harmonics to " + out);
                    return 0;
                }
                if ("zeros".equals(dataset)) {
                    final List<RiemannZeta.ZeroCandidate> candidates = RiemannZeta.scanCriticalLine(
                            args.doubleOption("start", 10.0), args.doubleOption("end", 40.0), args.doubleOption("step", 0.1),
                            args.intOption("terms", 10000), args.intOption("max-results", 8));
                    DataExporters.exportZeros(out, candidates, format);
                    System.out.println("Exported zeros to " + out);
                    return 0;
                }
                throw new IllegalArgumentException("Unknown export dataset: " + dataset);
            }
            case "benchmark": {
                final ReferenceBenchmarks.BenchmarkReport report = ReferenceBenchmarks.runDefault();
                System.out.print(args.has("json") ? report.toJson() + System.lineSeparator() : report.toText());
                return report.success() ? 0 : 2;
            }
            case "visualize": {
                PHCVisualizer.launch();
                return 0;
            }
            case "webgl": {
                final Path index = WebGLExporter.prepare(Path.of("."), !args.has("no-open"));
                System.out.println("WebGL visualization prepared: " + index.toAbsolutePath());
                return 0;
            }
            case "credibility": {
                printCredibilityAssessment();
                return 0;
            }
            default:
                throw new IllegalArgumentException("Unknown command: " + args.command);
        }
    }

    private static String normalizeCommand(final String command) {
        switch (command) {
            case "--visual": case "--visualize": case "gui": return "visualize";
            case "--webgl": case "web": return "webgl";
            case "--bench": case "bench": case "--benchmark": return "benchmark";
            case "--export": return "export";
            case "--zeros": return "zeros";
            case "--zeta": return "zeta";
            case "--zeta-real": return "zeta-real";
            case "--credibility": return "credibility";
            default: return command;
        }
    }

    private static void printZeroJson(final List<RiemannZeta.ZeroCandidate> candidates) {
        System.out.println("[");
        for (int i = 0; i < candidates.size(); i++) {
            System.out.print("  " + candidates.get(i).toJson());
            System.out.println(i + 1 == candidates.size() ? "" : ",");
        }
        System.out.println("]");
    }

    private static String defaultExportName(final String dataset, final String format) {
        return "exports/phc-" + dataset + "." + format.toLowerCase(Locale.ROOT);
    }

    private static void printCredibilityAssessment() {
        System.out.println("PHCSystem credibility assessment");
        System.out.println("Software: credible as a numerical/research toolkit when outputs are benchmarked and labelled experimental.");
        System.out.println("Prime routines: credible for deterministic computation and reference benchmarking.");
        System.out.println("Zeta routines: credible for educational/numerical exploration; not a proof engine and not a replacement for PARI/GP, SageMath, Arb, Mathematica, or rigorous interval arithmetic.");
        System.out.println("Λ-RPM / Prime Harmonics theory: speculative unless formal definitions, theorems, proofs, peer review, and reproducible comparisons are supplied.");
        System.out.println("Commercial positioning: sell it as research software, visualization, educational tooling, or experimental analytics—not as a verified proof of the Riemann Hypothesis or new mathematics until independently validated.");
    }

    private static void printHelp() {
        System.out.println(VERSION);
        System.out.println("Commands and aliases:");
        System.out.println("  eval <expression>                                   Evaluate math expression/functions");
        System.out.println("  prime <n>                                           Test primality");
        System.out.println("  sieve <limit>                                       List primes <= limit");
        System.out.println("  nthprime <n>                                        Return nth prime");
        System.out.println("  harmonics <limit> <t>                               Prime harmonic signal report");
        System.out.println("  zeta|--zeta <t> <terms>                             Approximate zeta(0.5 + i t)");
        System.out.println("  zeta-real|--zeta-real <s> <terms> [--precision N]   High-precision real zeta for integer s > 1");
        System.out.println("  zeros|--zeros <start> <end> <step> <terms> <max>    Scan zero candidates");
        System.out.println("  export harmonics --csv|--json --out <file> [--limit N --start A --end B --step S]");
        System.out.println("  export zeros --csv|--json --out <file> [--start A --end B --step S --terms N --max-results M]");
        System.out.println("  benchmark|bench|--benchmark [--json]                Compare against known prime/zeta references");
        System.out.println("  visualize|--visual|--visualize|gui                  Launch Swing visualizer");
        System.out.println("  webgl|--webgl [--no-open]                           Generate/open WebGL visualization");
        System.out.println("  credibility|--credibility                           Evaluate math/theory credibility");
        System.out.println("  --version | version                                 Print version");
        System.out.println("Expression functions: sin, cos, tan, sqrt, log, abs, prime, pi_count, nthprime, zeta");
    }

    private static final class Args {
        private final String command;
        private final List<String> positionals;
        private final Map<String, String> options;

        private Args(final String command, final List<String> positionals, final Map<String, String> options) {
            this.command = command;
            this.positionals = positionals;
            this.options = options;
        }

        static Args parse(final String[] raw) {
            String command = null;
            final List<String> pos = new ArrayList<>();
            final Map<String, String> opts = new HashMap<>();
            int i = 0;
            while (i < raw.length) {
                final String token = raw[i];
                if (token.startsWith("--")) {
                    final String name;
                    final String value;
                    final int eq = token.indexOf('=');
                    if (eq > 2) {
                        name = token.substring(2, eq);
                        value = token.substring(eq + 1);
                    } else {
                        name = token.substring(2);
                        if (i + 1 < raw.length && !raw[i + 1].startsWith("--") && expectsValue(name)) {
                            value = raw[++i];
                        } else {
                            value = "true";
                        }
                    }
                    opts.put(name, value);
                    if (command == null && isCommandFlag(token)) command = token;
                } else if (command == null) {
                    command = token;
                } else {
                    pos.add(token);
                }
                i++;
            }
            return new Args(command, List.copyOf(pos), Map.copyOf(opts));
        }

        private static boolean isCommandFlag(final String token) {
            return "--visual".equals(token) || "--visualize".equals(token) || "--webgl".equals(token) || "--benchmark".equals(token) || "--bench".equals(token) || "--credibility".equals(token) || "--version".equals(token);
        }

        private static boolean expectsValue(final String name) {
            return "out".equals(name) || "format".equals(name) || "limit".equals(name) || "start".equals(name) || "end".equals(name) || "step".equals(name) || "terms".equals(name) || "max-results".equals(name) || "precision".equals(name);
        }

        boolean has(final String name) { return options.containsKey(name); }
        String option(final String name, final String def) { return options.getOrDefault(name, def); }
        int intOption(final String name, final int def) { return options.containsKey(name) ? Integer.parseInt(options.get(name)) : def; }
        double doubleOption(final String name, final double def) { return options.containsKey(name) ? Double.parseDouble(options.get(name)) : def; }
        String stringAt(final int index, final String message) { if (positionals.size() <= index) throw new IllegalArgumentException(message); return positionals.get(index); }
        int intAt(final int index, final String message) { return Integer.parseInt(stringAt(index, message)); }
        long longAt(final int index, final String message) { return Long.parseLong(stringAt(index, message)); }
        double doubleAt(final int index, final String message) { return Double.parseDouble(stringAt(index, message)); }
        String remainingJoined() { return String.join(" ", positionals); }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
