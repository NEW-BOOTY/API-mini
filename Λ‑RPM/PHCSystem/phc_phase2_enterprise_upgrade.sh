#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
# PHCSystem Phase 2 Enterprise Upgrade — CLI, benchmarks, precision, exports, WebGL, packaging, credibility assessment.
# Copyright © 2026, Devin B. Royal. All rights reserved.

set -Eeuo pipefail
IFS=$'\n\t'

ROOT="$(pwd)"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="$ROOT/.phc_phase2_backup_$STAMP"
MAIN_CLASS="com.devinroyal.phc.cli.PHCMain"

log() { printf '[PHC-PHASE2] %s\n' "$*"; }
fail() { printf '[PHC-PHASE2][ERROR] %s\n' "$*" >&2; exit 1; }
require() { command -v "$1" >/dev/null 2>&1 || fail "Required command not found: $1"; }
write_file() { local p="$1"; mkdir -p "$(dirname "$p")"; cat > "$p"; }

[[ -d "$ROOT/src/main/java/com/devinroyal/phc" ]] || fail "Run this from the upgraded PHCSystem root containing src/main/java/com/devinroyal/phc."
require javac
require jar

mkdir -p "$BACKUP_DIR"
for item in src scripts docs webgl build.sh run.sh test.sh package.sh README.md WWWW.md; do
  [[ -e "$ROOT/$item" ]] && cp -a "$ROOT/$item" "$BACKUP_DIR/"
done
log "Backup created: $BACKUP_DIR"

mkdir -p \
  "$ROOT/src/main/java/com/devinroyal/phc/cli" \
  "$ROOT/src/main/java/com/devinroyal/phc/export" \
  "$ROOT/src/main/java/com/devinroyal/phc/benchmark" \
  "$ROOT/src/main/java/com/devinroyal/phc/precision" \
  "$ROOT/src/main/java/com/devinroyal/phc/visual" \
  "$ROOT/src/test/java/com/devinroyal/phc/tests" \
  "$ROOT/scripts" "$ROOT/docs" "$ROOT/webgl" "$ROOT/examples"

write_file "$ROOT/src/main/java/com/devinroyal/phc/export/DataExporters.java" <<'JAVA'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.export;

import com.devinroyal.phc.core.PrimeHarmonicAnalyzer;
import com.devinroyal.phc.riemann.RiemannZeta;
import java.io.IOException;
import java.io.PrintWriter;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Locale;

public final class DataExporters {
    private DataExporters() {}

    public static void exportHarmonics(final Path output, final int limit, final double start, final double end, final double step, final String format) throws IOException {
        validateRange(start, end, step);
        Files.createDirectories(output.toAbsolutePath().getParent() == null ? Path.of(".") : output.toAbsolutePath().getParent());
        final PrimeHarmonicAnalyzer analyzer = new PrimeHarmonicAnalyzer();
        if ("csv".equalsIgnoreCase(format)) {
            try (PrintWriter writer = new PrintWriter(Files.newBufferedWriter(output, StandardCharsets.UTF_8))) {
                writer.println("t,signal,energy,prime_count,dominant_prime");
                for (double t = start; t <= end + 1e-12; t += step) {
                    final PrimeHarmonicAnalyzer.HarmonicReport r = analyzer.analyze(limit, t);
                    writer.printf(Locale.ROOT, "%.12f,%.12f,%.12f,%d,%d%n", t, r.signal, r.energy, r.primeCount, r.dominantPrime);
                }
            }
            return;
        }
        if ("json".equalsIgnoreCase(format)) {
            try (PrintWriter writer = new PrintWriter(Files.newBufferedWriter(output, StandardCharsets.UTF_8))) {
                writer.printf(Locale.ROOT, "{\"type\":\"harmonics\",\"limit\":%d,\"start\":%.12f,\"end\":%.12f,\"step\":%.12f,\"rows\":[%n", limit, start, end, step);
                boolean first = true;
                for (double t = start; t <= end + 1e-12; t += step) {
                    final PrimeHarmonicAnalyzer.HarmonicReport r = analyzer.analyze(limit, t);
                    if (!first) writer.println(',');
                    writer.printf(Locale.ROOT, "{\"t\":%.12f,\"signal\":%.12f,\"energy\":%.12f,\"primeCount\":%d,\"dominantPrime\":%d}", t, r.signal, r.energy, r.primeCount, r.dominantPrime);
                    first = false;
                }
                writer.println("\n]}");
            }
            return;
        }
        throw new IllegalArgumentException("Unsupported export format: " + format + ". Use csv or json.");
    }

    public static void exportZeros(final Path output, final List<RiemannZeta.ZeroCandidate> candidates, final String format) throws IOException {
        Files.createDirectories(output.toAbsolutePath().getParent() == null ? Path.of(".") : output.toAbsolutePath().getParent());
        if ("csv".equalsIgnoreCase(format)) {
            try (PrintWriter writer = new PrintWriter(Files.newBufferedWriter(output, StandardCharsets.UTF_8))) {
                writer.println("t,magnitude,real,imaginary");
                for (RiemannZeta.ZeroCandidate z : candidates) {
                    writer.printf(Locale.ROOT, "%.12f,%.12e,%.12e,%.12e%n", z.t, z.magnitude, z.value.real(), z.value.imaginary());
                }
            }
            return;
        }
        if ("json".equalsIgnoreCase(format)) {
            try (PrintWriter writer = new PrintWriter(Files.newBufferedWriter(output, StandardCharsets.UTF_8))) {
                writer.println("[");
                for (int i = 0; i < candidates.size(); i++) {
                    writer.print("  " + candidates.get(i).toJson());
                    writer.println(i + 1 == candidates.size() ? "" : ",");
                }
                writer.println("]");
            }
            return;
        }
        throw new IllegalArgumentException("Unsupported export format: " + format + ". Use csv or json.");
    }

    private static void validateRange(final double start, final double end, final double step) {
        if (!Double.isFinite(start) || !Double.isFinite(end) || !Double.isFinite(step)) throw new IllegalArgumentException("Range values must be finite.");
        if (end < start || step <= 0.0) throw new IllegalArgumentException("Invalid range. Expected end >= start and step > 0.");
        if (((end - start) / step) > 1_000_000) throw new IllegalArgumentException("Export refused: too many rows. Increase step or reduce range.");
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
JAVA

write_file "$ROOT/src/main/java/com/devinroyal/phc/precision/HighPrecisionZeta.java" <<'JAVA'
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
JAVA

write_file "$ROOT/src/main/java/com/devinroyal/phc/benchmark/ReferenceBenchmarks.java" <<'JAVA'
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
JAVA

write_file "$ROOT/src/main/java/com/devinroyal/phc/visual/WebGLExporter.java" <<'JAVA'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.visual;

import com.devinroyal.phc.export.DataExporters;
import java.awt.Desktop;
import java.io.IOException;
import java.net.URI;
import java.nio.file.Files;
import java.nio.file.Path;

public final class WebGLExporter {
    private WebGLExporter() {}

    public static Path prepare(final Path projectRoot, final boolean openBrowser) throws IOException {
        final Path webglDir = projectRoot.resolve("webgl");
        final Path dataDir = webglDir.resolve("data");
        Files.createDirectories(dataDir);
        DataExporters.exportHarmonics(dataDir.resolve("phc-signal.json"), 250, 0.0, 80.0, 0.08, "json");
        final Path index = webglDir.resolve("index.html");
        if (openBrowser && Desktop.isDesktopSupported()) {
            try {
                Desktop.getDesktop().browse(index.toUri());
            } catch (UnsupportedOperationException ignored) {
                // Browser launch is optional; caller receives path either way.
            }
        }
        return index;
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
JAVA

# Upgrade RiemannZeta with Kahan summation for real zeta while preserving public API.
python3 - <<'PY' "$ROOT/src/main/java/com/devinroyal/phc/riemann/RiemannZeta.java"
from pathlib import Path
import sys
p=Path(sys.argv[1])
s=p.read_text()
old='''        double sum = 0.0;\n        for (int n = 1; n <= terms; n++) {\n            sum += Math.pow(n, -s);\n        }\n        return sum;'''
new='''        double sum = 0.0;\n        double compensation = 0.0;\n        for (int n = 1; n <= terms; n++) {\n            final double y = Math.pow(n, -s) - compensation;\n            final double t = sum + y;\n            compensation = (t - sum) - y;\n            sum = t;\n        }\n        return sum;'''
if old in s:
    s=s.replace(old,new)
p.write_text(s)
PY

write_file "$ROOT/src/main/java/com/devinroyal/phc/cli/PHCMain.java" <<'JAVA'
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
JAVA

write_file "$ROOT/webgl/index.html" <<'HTML'
<!-- Copyright © 2026 Devin B. Royal. All Rights Reserved. -->
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>PHCSystem WebGL Harmonic Field</title>
  <style>
    html, body { margin:0; width:100%; height:100%; background:#05070c; color:#e8f7ff; font-family:Inter,Arial,sans-serif; overflow:hidden; }
    #hud { position:fixed; top:18px; left:18px; z-index:2; padding:14px 16px; border:1px solid rgba(60,255,210,.35); border-radius:14px; background:rgba(0,0,0,.45); box-shadow:0 0 45px rgba(60,255,210,.12); }
    #hud h1 { margin:0 0 6px; font-size:18px; letter-spacing:.08em; }
    #hud p { margin:0; font-size:12px; opacity:.82; max-width:480px; line-height:1.4; }
    canvas { width:100vw; height:100vh; display:block; }
  </style>
</head>
<body>
  <div id="hud"><h1>PHCSystem — WebGL Harmonic Field</h1><p>Real-time rendering of exported prime harmonic signal data. Generate fresh data with: <code>java -jar dist/phcsystem.jar webgl</code></p></div>
  <canvas id="gl"></canvas>
  <script>
    const canvas = document.getElementById('gl');
    const gl = canvas.getContext('webgl', { antialias: true });
    if (!gl) throw new Error('WebGL unavailable');
    function resize(){ canvas.width = innerWidth * devicePixelRatio; canvas.height = innerHeight * devicePixelRatio; gl.viewport(0,0,canvas.width,canvas.height); }
    addEventListener('resize', resize); resize();
    const vs = `attribute vec2 p; attribute float a; varying float v; void main(){ v=a; gl_PointSize=2.4; gl_Position=vec4(p,0.0,1.0); }`;
    const fs = `precision mediump float; varying float v; void main(){ float g=0.45+0.55*sin(v*8.0); gl_FragColor=vec4(0.08+g*.1,0.75+g*.25,0.65+g*.18,0.95); }`;
    function shader(type, src){ const s=gl.createShader(type); gl.shaderSource(s,src); gl.compileShader(s); if(!gl.getShaderParameter(s,gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s; }
    const prg=gl.createProgram(); gl.attachShader(prg,shader(gl.VERTEX_SHADER,vs)); gl.attachShader(prg,shader(gl.FRAGMENT_SHADER,fs)); gl.linkProgram(prg); gl.useProgram(prg);
    const pLoc=gl.getAttribLocation(prg,'p'), aLoc=gl.getAttribLocation(prg,'a');
    let points = [];
    async function load(){
      try { const r = await fetch('data/phc-signal.json'); const j = await r.json(); points = j.rows || []; }
      catch(e) { points = Array.from({length:1200}, (_,i)=>({t:i/15, signal:Math.sin(i/17)*Math.cos(i/41), energy:1})); }
    }
    function frame(time){
      gl.clearColor(0.01,0.015,0.03,1); gl.clear(gl.COLOR_BUFFER_BIT);
      const n = points.length || 1; const data = new Float32Array(n*3);
      for(let i=0;i<n;i++){ const row=points[i]; const x = -1 + 2*i/(n-1); const y = Math.max(-.9, Math.min(.9, (row.signal||0)/4 + Math.sin(time/1400+i*.01)*.035)); data[i*3]=x; data[i*3+1]=y; data[i*3+2]=row.energy||0; }
      const buf=gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER,buf); gl.bufferData(gl.ARRAY_BUFFER,data,gl.DYNAMIC_DRAW);
      gl.enableVertexAttribArray(pLoc); gl.vertexAttribPointer(pLoc,2,gl.FLOAT,false,12,0);
      gl.enableVertexAttribArray(aLoc); gl.vertexAttribPointer(aLoc,1,gl.FLOAT,false,12,8);
      gl.drawArrays(gl.LINE_STRIP,0,n); gl.drawArrays(gl.POINTS,0,n); gl.deleteBuffer(buf);
      requestAnimationFrame(frame);
    }
    load().then(()=>requestAnimationFrame(frame));
  </script>
</body>
</html>
<!-- Copyright © 2026 Devin B. Royal. All Rights Reserved. -->
HTML

write_file "$ROOT/docs/CREDIBILITY_ASSESSMENT.md" <<'MD'
<!-- Copyright © 2026 Devin B. Royal. All Rights Reserved. -->
# PHCSystem Credibility Assessment

## Engineering Credibility
PHCSystem is credible as a Java numerical research toolkit when it is presented as software for computation, visualization, benchmarking, and experimentation. Phase 2 adds deterministic CLI parsing, export pipelines, reference benchmarks, higher-precision real-zeta calculation for integer `s > 1`, WebGL visualization, and native packaging scaffolds.

## Mathematical Credibility
The prime utilities and reference checks are standard computational number theory. The zeta critical-line scanner is useful for education and exploratory numerical work, but it is not rigorous proof machinery. A serious claim about zeta zeros or the Riemann Hypothesis requires formal definitions, proofs, independent review, reproducible datasets, and ideally interval arithmetic or validated numerics.

## Λ-RPM / Prime Harmonics Status
The Λ-RPM / Prime Harmonics framing should be labeled experimental until it has precise definitions, falsifiable predictions, comparison against known methods, peer review, and independent reproduction. Without that, it is a speculative theory implemented in real software, not established mathematics.

## Commercially Safe Positioning
Safe: research toolkit, visualization engine, educational number-theory package, numerical experimentation workbench, data export pipeline.

Unsafe: claiming proven Riemann Hypothesis results, guaranteed prime prediction, or mathematically validated new theory without external validation.

<!-- Copyright © 2026 Devin B. Royal. All Rights Reserved. -->
MD

write_file "$ROOT/scripts/phc" <<'SH'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
APP_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
exec java -jar "$APP_HOME/dist/phcsystem.jar" "$@"
# Copyright © 2026, Devin B. Royal. All rights reserved.
SH
chmod +x "$ROOT/scripts/phc"

write_file "$ROOT/package.sh" <<'SH'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="PHCSystem"
VERSION="2.0.0"
DIST="$ROOT/dist"
PKG="$ROOT/packages"
mkdir -p "$PKG"
"$ROOT/build.sh"
OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"
BUNDLE="$PKG/${APP}-${VERSION}-${OS}-${ARCH}"
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/bin" "$BUNDLE/lib" "$BUNDLE/docs" "$BUNDLE/webgl"
cp "$DIST/phcsystem.jar" "$BUNDLE/lib/"
cp "$ROOT/scripts/phc" "$BUNDLE/bin/phc"
cp -a "$ROOT/docs"/* "$BUNDLE/docs/" 2>/dev/null || true
cp -a "$ROOT/webgl"/* "$BUNDLE/webgl/" 2>/dev/null || true
cat > "$BUNDLE/README-FIRST.txt" <<TXT
PHCSystem ${VERSION}
Run: ./bin/phc --help
Benchmark: ./bin/phc benchmark
WebGL: ./bin/phc webgl --no-open, then open webgl/index.html
TXT
( cd "$PKG" && tar -czf "${APP}-${VERSION}-${OS}-${ARCH}.tar.gz" "$(basename "$BUNDLE")" )
if command -v jpackage >/dev/null 2>&1; then
  mkdir -p "$PKG/native"
  jpackage --type app-image --name "$APP" --input "$DIST" --main-jar phcsystem.jar --main-class com.devinroyal.phc.cli.PHCMain --dest "$PKG/native" || true
fi
printf 'Packaged: %s\n' "$PKG/${APP}-${VERSION}-${OS}-${ARCH}.tar.gz"
# Copyright © 2026, Devin B. Royal. All rights reserved.
SH
chmod +x "$ROOT/package.sh"

write_file "$ROOT/build.sh" <<'SH'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$ROOT/build/classes"
TEST_DIR="$ROOT/build/test-classes"
DIST_DIR="$ROOT/dist"
rm -rf "$ROOT/build" "$DIST_DIR"
mkdir -p "$BUILD_DIR" "$TEST_DIR" "$DIST_DIR"
find "$ROOT/src/main/java" -name '*.java' | sort > "$ROOT/build/sources.txt"
javac -encoding UTF-8 -Xlint:all -Werror -d "$BUILD_DIR" @"$ROOT/build/sources.txt"
jar --create --file "$DIST_DIR/phcsystem.jar" --main-class com.devinroyal.phc.cli.PHCMain -C "$BUILD_DIR" .
find "$ROOT/src/test/java" -name '*.java' | sort > "$ROOT/build/test-sources.txt"
javac -encoding UTF-8 -Xlint:all -Werror -cp "$BUILD_DIR" -d "$TEST_DIR" @"$ROOT/build/test-sources.txt"
java -cp "$BUILD_DIR:$TEST_DIR" com.devinroyal.phc.tests.PHCTestSuite
java -jar "$DIST_DIR/phcsystem.jar" benchmark >/dev/null
printf 'Built %s\n' "$DIST_DIR/phcsystem.jar"
# Copyright © 2026, Devin B. Royal. All rights reserved.
SH
chmod +x "$ROOT/build.sh"

write_file "$ROOT/run.sh" <<'SH'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ -f "$ROOT/dist/phcsystem.jar" ]] || "$ROOT/build.sh"
exec java -jar "$ROOT/dist/phcsystem.jar" "$@"
# Copyright © 2026, Devin B. Royal. All rights reserved.
SH
chmod +x "$ROOT/run.sh"

write_file "$ROOT/test.sh" <<'SH'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
"$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/build.sh"
# Copyright © 2026, Devin B. Royal. All rights reserved.
SH
chmod +x "$ROOT/test.sh"

# Append stronger tests without assuming external test frameworks.
python3 - <<'PY' "$ROOT/src/test/java/com/devinroyal/phc/tests/PHCTestSuite.java"
from pathlib import Path
import sys
p=Path(sys.argv[1])
s=p.read_text()
if 'ReferenceBenchmarks' not in s:
    s=s.replace('import com.devinroyal.phc.riemann.RiemannZeta;','import com.devinroyal.phc.riemann.RiemannZeta;\nimport com.devinroyal.phc.benchmark.ReferenceBenchmarks;\nimport com.devinroyal.phc.precision.HighPrecisionZeta;')
    s=s.replace('        testZeta();\n        System.out.println("PHC tests passed.");','        testZeta();\n        testPhase2();\n        System.out.println("PHC tests passed.");')
    insert='''\n    private static void testPhase2() {\n        assertTrue(ReferenceBenchmarks.runDefault().success(), "reference benchmarks should pass");\n        assertTrue(HighPrecisionZeta.zetaIntegerS(2, 1000, 32).doubleValue() > 1.64, "high precision zeta lower bound");\n    }\n'''
    s=s.replace('\n    private static void assertTrue', insert+'\n    private static void assertTrue')
p.write_text(s)
PY

# Update README with Phase 2 commands.
cat > "$ROOT/README.md" <<'MD'
<!-- Copyright © 2026 Devin B. Royal. All Rights Reserved. -->
# PHCSystem — Prime Harmonics Calculus Research Toolkit

PHCSystem is a Java 17+ number-theory and numerical-analysis toolkit for prime computation, expression evaluation, prime-harmonic signal exploration, Riemann-zeta experimentation, data export, benchmarking, and visualization.

## Build
```bash
./build.sh
```

## Core Usage
```bash
java -jar dist/phcsystem.jar --help
java -jar dist/phcsystem.jar prime 7919
java -jar dist/phcsystem.jar eval "nthprime(100) + pi_count(1000)"
java -jar dist/phcsystem.jar zeta 14.134725 25000
java -jar dist/phcsystem.jar zeta-real 2 50000 --precision 80
java -jar dist/phcsystem.jar zeros 10 40 0.1 15000 8
```

## GNU-Style Aliases
```bash
java -jar dist/phcsystem.jar --visual
java -jar dist/phcsystem.jar --webgl
java -jar dist/phcsystem.jar --benchmark
java -jar dist/phcsystem.jar --credibility
```

## Data Exports
```bash
java -jar dist/phcsystem.jar export harmonics --csv --out exports/harmonics.csv --limit 250 --start 0 --end 80 --step 0.1
java -jar dist/phcsystem.jar export harmonics --json --out exports/harmonics.json
java -jar dist/phcsystem.jar export zeros --csv --out exports/zeros.csv --start 10 --end 40 --step 0.1 --terms 15000 --max-results 8
```

## Benchmarks
```bash
java -jar dist/phcsystem.jar benchmark
java -jar dist/phcsystem.jar benchmark --json
```

The benchmark suite compares prime-counting, nth-prime results, real zeta values, and first critical-line zero neighborhoods against known reference values.

## Visualization
```bash
java -jar dist/phcsystem.jar visualize
java -jar dist/phcsystem.jar --visual
java -jar dist/phcsystem.jar webgl
```

The WebGL visualizer is dependency-free static HTML/JavaScript and consumes generated JSON data at `webgl/data/phc-signal.json`.

## Packaging
```bash
./package.sh
```

This creates a portable `.tar.gz` package and attempts a native app image with `jpackage` when available.

## Scientific Warning
PHCSystem is credible as software and useful as a research/education toolkit. The Λ-RPM / Prime Harmonics theory itself remains experimental unless supported by formal proofs, peer review, and reproducible independent validation.

<!-- Copyright © 2026 Devin B. Royal. All Rights Reserved. -->
MD

./build.sh
log "Phase 2 upgrade complete. Try: java -jar dist/phcsystem.jar --help"
