#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
# PHCSystem Realizer — transforms the PHC/Λ-RPM prototype into a runnable Java research toolkit.
# Copyright © 2026, Devin B. Royal. All rights reserved.

set -Eeuo pipefail
IFS=$'\n\t'

ROOT="$(pwd)"
STAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="${ROOT}/.phc_backup_${STAMP}"
PROJECT_NAME="PHCSystem"
MAIN_CLASS="com.devinroyal.phc.cli.PHCMain"
JAR_NAME="phcsystem.jar"

log() { printf '[PHC-REALIZER] %s\n' "$*"; }
warn() { printf '[PHC-REALIZER][WARN] %s\n' "$*" >&2; }
fail() { printf '[PHC-REALIZER][ERROR] %s\n' "$*" >&2; exit 1; }

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "Required command not found: $1"
}

write_file() {
  local path="$1"
  mkdir -p "$(dirname "$path")"
  cat > "$path"
}

backup_existing() {
  mkdir -p "$BACKUP_DIR"
  for item in BUILD WORKSPACE MODULE.bazel README.md build.sh run.sh test.sh src phc-interpreter PHC-PrimeHarmonicsCalculus docs examples; do
    if [[ -e "$ROOT/$item" ]]; then
      cp -a "$ROOT/$item" "$BACKUP_DIR/"
    fi
  done
  log "Backup created: $BACKUP_DIR"
}

clean_generated_tree() {
  rm -rf "$ROOT/src" "$ROOT/docs" "$ROOT/examples" "$ROOT/dist" "$ROOT/build" "$ROOT/out"
  mkdir -p "$ROOT/src/main/java/com/devinroyal/phc/cli"
  mkdir -p "$ROOT/src/main/java/com/devinroyal/phc/core"
  mkdir -p "$ROOT/src/main/java/com/devinroyal/phc/math"
  mkdir -p "$ROOT/src/main/java/com/devinroyal/phc/primes"
  mkdir -p "$ROOT/src/main/java/com/devinroyal/phc/riemann"
  mkdir -p "$ROOT/src/main/java/com/devinroyal/phc/visual"
  mkdir -p "$ROOT/src/test/java/com/devinroyal/phc/tests"
  mkdir -p "$ROOT/docs" "$ROOT/examples" "$ROOT/scripts"
}

write_sources() {
write_file "$ROOT/src/main/java/com/devinroyal/phc/math/Complex.java" <<'EOF'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.math;

import java.util.Locale;
import java.util.Objects;

public final class Complex {
    public static final Complex ZERO = new Complex(0.0, 0.0);
    public static final Complex ONE = new Complex(1.0, 0.0);
    public static final Complex I = new Complex(0.0, 1.0);

    private final double real;
    private final double imaginary;

    public Complex(final double real, final double imaginary) {
        if (!Double.isFinite(real) || !Double.isFinite(imaginary)) {
            throw new IllegalArgumentException("Complex components must be finite numbers.");
        }
        this.real = real;
        this.imaginary = imaginary;
    }

    public double real() { return real; }
    public double imaginary() { return imaginary; }

    public Complex add(final Complex other) {
        Objects.requireNonNull(other, "other");
        return new Complex(real + other.real, imaginary + other.imaginary);
    }

    public Complex subtract(final Complex other) {
        Objects.requireNonNull(other, "other");
        return new Complex(real - other.real, imaginary - other.imaginary);
    }

    public Complex multiply(final Complex other) {
        Objects.requireNonNull(other, "other");
        return new Complex(real * other.real - imaginary * other.imaginary,
                real * other.imaginary + imaginary * other.real);
    }

    public Complex divide(final Complex other) {
        Objects.requireNonNull(other, "other");
        final double denominator = other.real * other.real + other.imaginary * other.imaginary;
        if (denominator == 0.0) {
            throw new ArithmeticException("Complex division by zero.");
        }
        return new Complex((real * other.real + imaginary * other.imaginary) / denominator,
                (imaginary * other.real - real * other.imaginary) / denominator);
    }

    public Complex scale(final double scalar) {
        if (!Double.isFinite(scalar)) {
            throw new IllegalArgumentException("Scalar must be finite.");
        }
        return new Complex(real * scalar, imaginary * scalar);
    }

    public Complex negate() { return new Complex(-real, -imaginary); }
    public double abs() { return Math.hypot(real, imaginary); }
    public double absSquared() { return real * real + imaginary * imaginary; }
    public Complex conjugate() { return new Complex(real, -imaginary); }

    public Complex exp() {
        final double er = Math.exp(real);
        return new Complex(er * Math.cos(imaginary), er * Math.sin(imaginary));
    }

    public Complex log() {
        return new Complex(Math.log(abs()), Math.atan2(imaginary, real));
    }

    public Complex pow(final Complex exponent) {
        Objects.requireNonNull(exponent, "exponent");
        if (abs() == 0.0) {
            if (exponent.real == 0.0 && exponent.imaginary == 0.0) {
                return ONE;
            }
            return ZERO;
        }
        return log().multiply(exponent).exp();
    }

    public static Complex fromPolar(final double radius, final double theta) {
        if (!Double.isFinite(radius) || !Double.isFinite(theta)) {
            throw new IllegalArgumentException("Polar components must be finite.");
        }
        return new Complex(radius * Math.cos(theta), radius * Math.sin(theta));
    }

    @Override
    public String toString() {
        return String.format(Locale.ROOT, "%.12f%+.12fi", real, imaginary);
    }

    @Override
    public boolean equals(final Object obj) {
        if (this == obj) return true;
        if (!(obj instanceof Complex)) return false;
        final Complex other = (Complex) obj;
        return Double.compare(real, other.real) == 0 && Double.compare(imaginary, other.imaginary) == 0;
    }

    @Override
    public int hashCode() {
        return Objects.hash(real, imaginary);
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
EOF

write_file "$ROOT/src/main/java/com/devinroyal/phc/primes/PrimeToolkit.java" <<'EOF'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.primes;

import java.math.BigInteger;
import java.util.ArrayList;
import java.util.BitSet;
import java.util.Collections;
import java.util.List;

public final class PrimeToolkit {
    private PrimeToolkit() {}

    public static boolean isPrime(final long value) {
        if (value < 2) return false;
        if (value == 2 || value == 3) return true;
        if ((value & 1L) == 0 || value % 3 == 0) return false;
        if (value < 4_759_123_141L) {
            for (long i = 5; i * i <= value; i += 6) {
                if (value % i == 0 || value % (i + 2) == 0) return false;
            }
            return true;
        }
        return BigInteger.valueOf(value).isProbablePrime(40);
    }

    public static List<Integer> sieve(final int limit) {
        if (limit < 2) return Collections.emptyList();
        final BitSet composite = new BitSet(limit + 1);
        final List<Integer> primes = new ArrayList<>();
        for (int p = 2; p <= limit; p++) {
            if (!composite.get(p)) {
                primes.add(p);
                if ((long) p * p <= limit) {
                    for (long q = (long) p * p; q <= limit; q += p) {
                        composite.set((int) q);
                    }
                }
            }
        }
        return primes;
    }

    public static int primeCount(final int limit) {
        return sieve(limit).size();
    }

    public static long nthPrime(final int n) {
        if (n <= 0) throw new IllegalArgumentException("n must be positive.");
        if (n == 1) return 2L;
        int estimate = n < 6 ? 15 : (int) Math.ceil(n * (Math.log(n) + Math.log(Math.log(n)))) + 8;
        while (true) {
            final List<Integer> primes = sieve(estimate);
            if (primes.size() >= n) return primes.get(n - 1);
            estimate *= 2;
        }
    }

    public static long nextPrime(final long value) {
        if (value <= 2) return 2L;
        long candidate = (value % 2 == 0) ? value + 1 : value;
        while (!isPrime(candidate)) {
            if (candidate > Long.MAX_VALUE - 2) throw new ArithmeticException("Prime search overflow.");
            candidate += 2;
        }
        return candidate;
    }

    public static double vonMangoldt(final long n) {
        if (n < 2) return 0.0;
        for (long p = 2; p * p <= n; p = nextPrime(p + 1)) {
            long power = p;
            while (power < n && power <= Long.MAX_VALUE / p) power *= p;
            if (power == n) return Math.log(p);
        }
        return isPrime(n) ? Math.log(n) : 0.0;
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
EOF

write_file "$ROOT/src/main/java/com/devinroyal/phc/core/SpectralPrime.java" <<'EOF'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.core;

import com.devinroyal.phc.primes.PrimeToolkit;
import java.util.Locale;

public final class SpectralPrime {
    private final long prime;
    private final double logFrequency;
    private final double harmonicAmplitude;
    private final double phase;

    public SpectralPrime(final long prime) {
        if (!PrimeToolkit.isPrime(prime)) {
            throw new IllegalArgumentException("Value is not prime: " + prime);
        }
        this.prime = prime;
        this.logFrequency = Math.log(prime);
        this.harmonicAmplitude = 1.0 / Math.sqrt(prime);
        this.phase = (prime % 360L) * Math.PI / 180.0;
    }

    public long prime() { return prime; }
    public double logFrequency() { return logFrequency; }
    public double harmonicAmplitude() { return harmonicAmplitude; }
    public double phase() { return phase; }

    public double sample(final double t) {
        if (!Double.isFinite(t)) throw new IllegalArgumentException("t must be finite.");
        return harmonicAmplitude * Math.cos(logFrequency * t + phase);
    }

    @Override
    public String toString() {
        return String.format(Locale.ROOT, "SpectralPrime{p=%d, logFrequency=%.12f, amplitude=%.12f, phase=%.12f}",
                prime, logFrequency, harmonicAmplitude, phase);
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
EOF

write_file "$ROOT/src/main/java/com/devinroyal/phc/core/PrimeHarmonicAnalyzer.java" <<'EOF'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.core;

import com.devinroyal.phc.primes.PrimeToolkit;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public final class PrimeHarmonicAnalyzer {
    public HarmonicReport analyze(final int limit, final double t) {
        if (limit < 2) throw new IllegalArgumentException("limit must be >= 2.");
        if (!Double.isFinite(t)) throw new IllegalArgumentException("t must be finite.");
        final List<Integer> primes = PrimeToolkit.sieve(limit);
        double signal = 0.0;
        double energy = 0.0;
        final List<SpectralPrime> spectrum = new ArrayList<>();
        for (final int p : primes) {
            final SpectralPrime sp = new SpectralPrime(p);
            spectrum.add(sp);
            final double sample = sp.sample(t);
            signal += sample;
            energy += sample * sample;
        }
        return new HarmonicReport(limit, t, primes.size(), signal, energy, spectrum);
    }

    public static final class HarmonicReport {
        public final int limit;
        public final double t;
        public final int primeCount;
        public final double signal;
        public final double energy;
        public final List<SpectralPrime> spectrum;

        private HarmonicReport(final int limit, final double t, final int primeCount, final double signal,
                               final double energy, final List<SpectralPrime> spectrum) {
            this.limit = limit;
            this.t = t;
            this.primeCount = primeCount;
            this.signal = signal;
            this.energy = energy;
            this.spectrum = List.copyOf(spectrum);
        }

        public String toJson() {
            return String.format(Locale.ROOT,
                    "{\"limit\":%d,\"t\":%.12f,\"primeCount\":%d,\"signal\":%.12f,\"energy\":%.12f}",
                    limit, t, primeCount, signal, energy);
        }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
EOF

write_file "$ROOT/src/main/java/com/devinroyal/phc/math/ExpressionEvaluator.java" <<'EOF'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.math;

import com.devinroyal.phc.primes.PrimeToolkit;
import com.devinroyal.phc.riemann.RiemannZeta;
import java.util.Locale;

public final class ExpressionEvaluator {
    public double evaluate(final String expression) {
        if (expression == null || expression.trim().isEmpty()) {
            throw new IllegalArgumentException("Expression cannot be empty.");
        }
        final Parser parser = new Parser(expression);
        final double value = parser.parseExpression();
        parser.skipWhitespace();
        if (!parser.isAtEnd()) {
            throw new IllegalArgumentException("Unexpected token at position " + parser.position + ": " + parser.peek());
        }
        if (!Double.isFinite(value)) {
            throw new ArithmeticException("Expression produced a non-finite result.");
        }
        return value;
    }

    private static final class Parser {
        private final String input;
        private int position;

        private Parser(final String input) {
            this.input = input;
        }

        private double parseExpression() {
            double value = parseTerm();
            while (true) {
                skipWhitespace();
                if (match('+')) value += parseTerm();
                else if (match('-')) value -= parseTerm();
                else return value;
            }
        }

        private double parseTerm() {
            double value = parsePower();
            while (true) {
                skipWhitespace();
                if (match('*')) value *= parsePower();
                else if (match('/')) {
                    final double divisor = parsePower();
                    if (divisor == 0.0) throw new ArithmeticException("Division by zero.");
                    value /= divisor;
                } else return value;
            }
        }

        private double parsePower() {
            double value = parseUnary();
            skipWhitespace();
            if (match('^')) value = Math.pow(value, parsePower());
            return value;
        }

        private double parseUnary() {
            skipWhitespace();
            if (match('+')) return parseUnary();
            if (match('-')) return -parseUnary();
            return parsePrimary();
        }

        private double parsePrimary() {
            skipWhitespace();
            if (match('(')) {
                final double value = parseExpression();
                expect(')');
                return value;
            }
            if (isLetter(peek())) {
                final String identifier = parseIdentifier().toLowerCase(Locale.ROOT);
                if ("pi".equals(identifier)) return Math.PI;
                if ("e".equals(identifier)) return Math.E;
                expect('(');
                final double arg = parseExpression();
                expect(')');
                return applyFunction(identifier, arg);
            }
            return parseNumber();
        }

        private double applyFunction(final String name, final double arg) {
            switch (name) {
                case "sin": return Math.sin(arg);
                case "cos": return Math.cos(arg);
                case "tan": return Math.tan(arg);
                case "sqrt":
                    if (arg < 0.0) throw new ArithmeticException("sqrt argument must be non-negative.");
                    return Math.sqrt(arg);
                case "log":
                    if (arg <= 0.0) throw new ArithmeticException("log argument must be positive.");
                    return Math.log(arg);
                case "abs": return Math.abs(arg);
                case "prime": return PrimeToolkit.isPrime(Math.round(arg)) ? 1.0 : 0.0;
                case "pi_count": return PrimeToolkit.primeCount(checkedInt(arg, "pi_count"));
                case "nthprime": return PrimeToolkit.nthPrime(checkedInt(arg, "nthprime"));
                case "zeta": return RiemannZeta.zetaReal(arg, 20_000);
                default: throw new IllegalArgumentException("Unknown function: " + name);
            }
        }

        private int checkedInt(final double value, final String function) {
            if (value < 0 || value > Integer.MAX_VALUE || Math.rint(value) != value) {
                throw new IllegalArgumentException(function + " expects a non-negative integer argument.");
            }
            return (int) value;
        }

        private double parseNumber() {
            skipWhitespace();
            final int start = position;
            while (!isAtEnd() && (Character.isDigit(peek()) || peek() == '.')) position++;
            if (!isAtEnd() && (peek() == 'e' || peek() == 'E')) {
                position++;
                if (!isAtEnd() && (peek() == '+' || peek() == '-')) position++;
                while (!isAtEnd() && Character.isDigit(peek())) position++;
            }
            if (start == position) throw new IllegalArgumentException("Expected number at position " + position + ".");
            return Double.parseDouble(input.substring(start, position));
        }

        private String parseIdentifier() {
            final int start = position;
            while (!isAtEnd() && (isLetter(peek()) || Character.isDigit(peek()) || peek() == '_')) position++;
            return input.substring(start, position);
        }

        private void expect(final char expected) {
            skipWhitespace();
            if (!match(expected)) throw new IllegalArgumentException("Expected '" + expected + "' at position " + position + ".");
        }

        private boolean match(final char c) {
            if (!isAtEnd() && input.charAt(position) == c) {
                position++;
                return true;
            }
            return false;
        }

        private char peek() { return isAtEnd() ? '\0' : input.charAt(position); }
        private boolean isAtEnd() { return position >= input.length(); }
        private void skipWhitespace() { while (!isAtEnd() && Character.isWhitespace(peek())) position++; }
        private boolean isLetter(final char c) { return Character.isLetter(c); }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
EOF

write_file "$ROOT/src/main/java/com/devinroyal/phc/riemann/RiemannZeta.java" <<'EOF'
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
        for (int n = 1; n <= terms; n++) {
            sum += Math.pow(n, -s);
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
EOF

write_file "$ROOT/src/main/java/com/devinroyal/phc/cli/PHCMain.java" <<'EOF'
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
EOF

write_file "$ROOT/src/main/java/com/devinroyal/phc/visual/PHCVisualizer.java" <<'EOF'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.visual;

import com.devinroyal.phc.core.PrimeHarmonicAnalyzer;
import javax.swing.JFrame;
import javax.swing.JPanel;
import javax.swing.SwingUtilities;
import java.awt.Color;
import java.awt.Dimension;
import java.awt.Graphics;
import java.awt.Graphics2D;
import java.awt.RenderingHints;

public final class PHCVisualizer {
    private PHCVisualizer() {}

    public static void launch() {
        SwingUtilities.invokeLater(() -> {
            final JFrame frame = new JFrame("PHCSystem Prime Harmonics Visualizer");
            frame.setDefaultCloseOperation(JFrame.EXIT_ON_CLOSE);
            frame.setContentPane(new HarmonicPanel());
            frame.pack();
            frame.setLocationRelativeTo(null);
            frame.setVisible(true);
        });
    }

    private static final class HarmonicPanel extends JPanel {
        private final PrimeHarmonicAnalyzer analyzer = new PrimeHarmonicAnalyzer();

        private HarmonicPanel() {
            setPreferredSize(new Dimension(960, 540));
            setBackground(Color.BLACK);
        }

        @Override
        protected void paintComponent(final Graphics graphics) {
            super.paintComponent(graphics);
            final Graphics2D g = (Graphics2D) graphics.create();
            try {
                g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
                g.setColor(new Color(32, 255, 180));
                final int midY = getHeight() / 2;
                int previousX = 0;
                int previousY = midY;
                for (int x = 0; x < getWidth(); x++) {
                    final double t = x / 28.0;
                    final double signal = analyzer.analyze(150, t).signal;
                    final int y = midY - (int) Math.round(signal * 42.0);
                    g.drawLine(previousX, previousY, x, y);
                    previousX = x;
                    previousY = y;
                }
                g.setColor(Color.WHITE);
                g.drawString("Prime harmonic signal over t using primes <= 150", 20, 28);
            } finally {
                g.dispose();
            }
        }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
EOF
}

write_tests() {
write_file "$ROOT/src/test/java/com/devinroyal/phc/tests/PHCTestSuite.java" <<'EOF'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.tests;

import com.devinroyal.phc.core.PrimeHarmonicAnalyzer;
import com.devinroyal.phc.math.ExpressionEvaluator;
import com.devinroyal.phc.primes.PrimeToolkit;
import com.devinroyal.phc.riemann.RiemannZeta;

public final class PHCTestSuite {
    private PHCTestSuite() {}

    public static void main(final String[] args) {
        testPrimes();
        testExpressions();
        testHarmonics();
        testZeta();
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
EOF
}

write_build_files() {
write_file "$ROOT/build.sh" <<'EOF'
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
printf 'Built %s\n' "$DIST_DIR/phcsystem.jar"
# Copyright © 2026, Devin B. Royal. All rights reserved.
EOF
chmod +x "$ROOT/build.sh"

write_file "$ROOT/run.sh" <<'EOF'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ ! -f "$ROOT/dist/phcsystem.jar" ]]; then
  "$ROOT/build.sh"
fi
exec java -jar "$ROOT/dist/phcsystem.jar" "$@"
# Copyright © 2026, Devin B. Royal. All rights reserved.
EOF
chmod +x "$ROOT/run.sh"

write_file "$ROOT/test.sh" <<'EOF'
#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
"$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/build.sh"
# Copyright © 2026, Devin B. Royal. All rights reserved.
EOF
chmod +x "$ROOT/test.sh"

write_file "$ROOT/BUILD" <<'EOF'
# Copyright © 2026, Devin B. Royal. All rights reserved.
package(default_visibility = ["//visibility:public"])
java_binary(
    name = "phcsystem",
    srcs = glob(["src/main/java/**/*.java"]),
    main_class = "com.devinroyal.phc.cli.PHCMain",
)
java_test(
    name = "phc_tests",
    srcs = glob(["src/test/java/**/*.java"]),
    test_class = "com.devinroyal.phc.tests.PHCTestSuite",
    deps = [":phcsystem"],
)
# Copyright © 2026, Devin B. Royal. All rights reserved.
EOF

write_file "$ROOT/WORKSPACE" <<'EOF'
# Copyright © 2026, Devin B. Royal. All rights reserved.
workspace(name = "phcsystem")
# Copyright © 2026, Devin B. Royal. All rights reserved.
EOF

write_file "$ROOT/MODULE.bazel" <<'EOF'
# Copyright © 2026, Devin B. Royal. All rights reserved.
module(name = "phcsystem", version = "1.0.0")
# Copyright © 2026, Devin B. Royal. All rights reserved.
EOF
}

write_docs() {
write_file "$ROOT/README.md" <<'EOF'
# PHCSystem — Prime Harmonics Calculus Research Toolkit

Copyright © 2026 Devin B. Royal. All Rights Reserved.

PHCSystem is now a runnable Java research toolkit for prime-number computation, symbolic expression evaluation, spectral-prime harmonic analysis, and numerical Riemann-zeta exploration.

This project does **not** claim to prove the Riemann Hypothesis. It provides deterministic numerical tools for experimentation, visualization, and reproducible research workflows.

## Build

```bash
./build.sh
```

## Run

```bash
./run.sh help
./run.sh eval '2 + 3 * nthprime(10)'
./run.sh prime 7919
./run.sh sieve 100
./run.sh harmonics 200 1.5
./run.sh zeta 14.134725 8000
./run.sh zeros 10 40 0.25 4000 5
./run.sh visualize
```

## What became real

- Real recursive-descent expression parser
- Real primality, sieve, prime counting, next-prime, nth-prime utilities
- Real spectral-prime signal model using logarithmic prime frequencies
- Real zeta approximation on the critical line using the Dirichlet eta continuation formula
- Real zero-candidate scanner that searches local minima of `|zeta(1/2+it)|`
- Real Swing visualizer
- Real build/test scripts with no external dependencies beyond JDK 17+

## Limitations

The zeta engine is numerical and educational/research-oriented. High-precision analytic number theory requires arbitrary-precision arithmetic and advanced algorithms beyond this lightweight no-dependency toolkit.

Copyright © 2026 Devin B. Royal. All Rights Reserved.
EOF

write_file "$ROOT/WWWW.md" <<'EOF'
# WWWW — PHCSystem

Copyright © 2026 Devin B. Royal. All Rights Reserved.

## What the project does

PHCSystem provides a Java command-line and visualization toolkit for prime computation, expression evaluation, spectral-prime harmonic analysis, and numerical Riemann-zeta exploration.

## What it will do

It can serve as the foundation for a larger mathematical research environment, educational simulator, symbolic math console, or prime-pattern experimentation platform.

## What it can fix

It replaces broken prototype behavior such as number-only parsing, fake proposition checks, placeholder zeta logic, and empty build files with deterministic, testable, runnable Java code.

## What problem it solves

It gives the PHC/Λ-RPM concept an executable base that can be compiled, tested, demonstrated, and extended without relying on speculative claims or non-runnable scaffolding.

Copyright © 2026 Devin B. Royal. All Rights Reserved.
EOF

write_file "$ROOT/examples/session.txt" <<'EOF'
# Copyright © 2026, Devin B. Royal. All rights reserved.
./run.sh eval 'sqrt(144) + pi_count(100)'
./run.sh nthprime 100
./run.sh harmonics 500 2.75
./run.sh zeros 10 50 0.2 5000 8
# Copyright © 2026, Devin B. Royal. All rights reserved.
EOF
}

validate() {
  require_command javac
  require_command jar
  require_command java
  "$ROOT/build.sh"
}

main() {
  log "Starting PHCSystem real-world upgrade in: $ROOT"
  backup_existing
  clean_generated_tree
  write_sources
  write_tests
  write_build_files
  write_docs
  validate
  log "Upgrade complete. Run: ./run.sh help"
  log "Backup available at: $BACKUP_DIR"
}

main "$@"
# Copyright © 2026, Devin B. Royal. All rights reserved.
