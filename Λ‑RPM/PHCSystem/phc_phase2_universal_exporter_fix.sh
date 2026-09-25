#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
IFS=$'\n\t'

log() { printf '[PHC-PHASE2-UNIVERSAL-FIX] %s\n' "$*"; }
fail() { printf '[PHC-PHASE2-UNIVERSAL-FIX][ERROR] %s\n' "$*" >&2; exit 1; }

ROOT="$(pwd)"
SRC="$ROOT/src/main/java"
EXPORT_DIR="$SRC/com/devinroyal/phc/export"
EXPORT_FILE="$EXPORT_DIR/DataExporters.java"
BACKUP="$ROOT/.phc_phase2_universal_exporter_fix_$(date +%Y%m%d_%H%M%S)"

[[ -d "$SRC" ]] || fail "Run this from the PHCSystem project root. Missing: $SRC"
mkdir -p "$BACKUP" "$EXPORT_DIR"
[[ -f "$EXPORT_FILE" ]] && cp "$EXPORT_FILE" "$BACKUP/DataExporters.java.bak"
log "Backup created: $BACKUP"

cat > "$EXPORT_FILE" <<'JAVA'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.export;

import java.io.IOException;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Objects;

/**
 * Dependency-light exporters for PHC analysis data.
 *
 * <p>This class intentionally avoids compile-time coupling to analyzer or zero-candidate
 * package names. That keeps Phase 2 compatible with different PHCSystem layouts while
 * still producing deterministic CSV/JSON output for downstream research pipelines.</p>
 */
public final class DataExporters {
    private DataExporters() {
        throw new IllegalStateException("Utility class");
    }

    public static void exportHarmonics(
            final Path output,
            final int limit,
            final double start,
            final double end,
            final double step,
            final String format
    ) throws IOException {
        validateOutput(output);
        if (limit < 2) {
            throw new IllegalArgumentException("limit must be >= 2");
        }
        if (!Double.isFinite(start) || !Double.isFinite(end) || !Double.isFinite(step)) {
            throw new IllegalArgumentException("start, end, and step must be finite");
        }
        if (step <= 0.0d) {
            throw new IllegalArgumentException("step must be > 0");
        }
        if (end < start) {
            throw new IllegalArgumentException("end must be >= start");
        }
        final String normalized = normalizeFormat(format);
        final List<Integer> primes = primesUpTo(limit);
        final StringBuilder builder = new StringBuilder(16_384);
        if ("csv".equals(normalized)) {
            builder.append("t,signal,energy,primeCount,dominantPrime\n");
            for (double t = start; t <= end + (step / 2.0d); t += step) {
                final HarmonicPoint point = analyze(primes, t);
                builder.append(String.format(Locale.ROOT, "%.12f,%.12f,%.12f,%d,%d%n",
                        t, point.signal(), point.energy(), primes.size(), point.dominantPrime()));
            }
        } else {
            builder.append("[\n");
            boolean first = true;
            for (double t = start; t <= end + (step / 2.0d); t += step) {
                final HarmonicPoint point = analyze(primes, t);
                if (!first) {
                    builder.append(",\n");
                }
                first = false;
                builder.append(String.format(Locale.ROOT,
                        "  {\"t\":%.12f,\"signal\":%.12f,\"energy\":%.12f,\"primeCount\":%d,\"dominantPrime\":%d}",
                        t, point.signal(), point.energy(), primes.size(), point.dominantPrime()));
            }
            builder.append("\n]\n");
        }
        write(output, builder.toString());
    }

    public static void exportZeros(final Path output, final List<?> candidates, final String format) throws IOException {
        validateOutput(output);
        final List<?> safeCandidates = candidates == null ? List.of() : List.copyOf(candidates);
        final String normalized = normalizeFormat(format);
        final StringBuilder builder = new StringBuilder(Math.max(1024, safeCandidates.size() * 128));
        if ("csv".equals(normalized)) {
            builder.append("index,t,value,residual,description\n");
            int index = 0;
            for (final Object candidate : safeCandidates) {
                final CandidateView view = CandidateView.from(candidate, index);
                builder.append(String.format(Locale.ROOT, "%d,%.12f,%.12f,%.12f,\"%s\"%n",
                        index, view.t(), view.value(), view.residual(), csvEscape(view.description())));
                index++;
            }
        } else {
            builder.append("[\n");
            int index = 0;
            for (final Object candidate : safeCandidates) {
                final CandidateView view = CandidateView.from(candidate, index);
                if (index > 0) {
                    builder.append(",\n");
                }
                builder.append(String.format(Locale.ROOT,
                        "  {\"index\":%d,\"t\":%.12f,\"value\":%.12f,\"residual\":%.12f,\"description\":\"%s\"}",
                        index, view.t(), view.value(), view.residual(), jsonEscape(view.description())));
                index++;
            }
            builder.append("\n]\n");
        }
        write(output, builder.toString());
    }

    private static void validateOutput(final Path output) {
        Objects.requireNonNull(output, "output path is required");
    }

    private static String normalizeFormat(final String format) {
        final String normalized = format == null ? "json" : format.trim().toLowerCase(Locale.ROOT);
        if (!"csv".equals(normalized) && !"json".equals(normalized)) {
            throw new IllegalArgumentException("format must be csv or json");
        }
        return normalized;
    }

    private static void write(final Path output, final String content) throws IOException {
        final Path parent = output.toAbsolutePath().getParent();
        if (parent != null) {
            Files.createDirectories(parent);
        }
        Files.writeString(output, content, StandardCharsets.UTF_8);
    }

    private static List<Integer> primesUpTo(final int limit) {
        final boolean[] composite = new boolean[limit + 1];
        final List<Integer> primes = new ArrayList<>();
        for (int value = 2; value <= limit; value++) {
            if (!composite[value]) {
                primes.add(Integer.valueOf(value));
                if ((long) value * (long) value <= limit) {
                    for (long multiple = (long) value * (long) value; multiple <= limit; multiple += value) {
                        composite[(int) multiple] = true;
                    }
                }
            }
        }
        return primes;
    }

    private static HarmonicPoint analyze(final List<Integer> primes, final double t) {
        double signal = 0.0d;
        double maxContribution = Double.NEGATIVE_INFINITY;
        int dominantPrime = 0;
        for (final Integer primeValue : primes) {
            final int prime = primeValue.intValue();
            final double contribution = Math.cos(t * Math.log(prime)) / Math.sqrt(prime);
            signal += contribution;
            final double magnitude = Math.abs(contribution);
            if (magnitude > maxContribution) {
                maxContribution = magnitude;
                dominantPrime = prime;
            }
        }
        return new HarmonicPoint(signal, signal * signal, dominantPrime);
    }

    private static String csvEscape(final String value) {
        return value.replace("\"", "\"\"");
    }

    private static String jsonEscape(final String value) {
        final StringBuilder escaped = new StringBuilder(value.length() + 16);
        for (int index = 0; index < value.length(); index++) {
            final char ch = value.charAt(index);
            switch (ch) {
                case '\\' -> escaped.append("\\\\");
                case '"' -> escaped.append("\\\"");
                case '\n' -> escaped.append("\\n");
                case '\r' -> escaped.append("\\r");
                case '\t' -> escaped.append("\\t");
                default -> {
                    if (ch < 0x20) {
                        escaped.append(String.format(Locale.ROOT, "\\u%04x", Integer.valueOf(ch)));
                    } else {
                        escaped.append(ch);
                    }
                }
            }
        }
        return escaped.toString();
    }

    private record HarmonicPoint(double signal, double energy, int dominantPrime) {
    }

    private record CandidateView(double t, double value, double residual, String description) {
        static CandidateView from(final Object source, final int index) {
            if (source == null) {
                return new CandidateView(index, Double.NaN, Double.NaN, "null");
            }
            final double t = firstNumber(source, index, "t", "height", "x", "position", "getT", "getHeight", "getX", "getPosition");
            final double value = firstNumber(source, Double.NaN, "value", "zetaValue", "signal", "getValue", "getZetaValue", "getSignal");
            final double residual = firstNumber(source, Math.abs(value), "residual", "error", "magnitude", "score", "getResidual", "getError", "getMagnitude", "getScore");
            return new CandidateView(t, value, residual, source.toString());
        }

        private static double firstNumber(final Object source, final double fallback, final String... names) {
            for (final String name : names) {
                final Double viaMethod = numberFromMethod(source, name);
                if (viaMethod != null) {
                    return viaMethod.doubleValue();
                }
                final Double viaField = numberFromField(source, name);
                if (viaField != null) {
                    return viaField.doubleValue();
                }
            }
            return fallback;
        }

        private static Double numberFromMethod(final Object source, final String name) {
            try {
                final Method method = source.getClass().getMethod(name);
                if (method.getParameterCount() != 0) {
                    return null;
                }
                final Object value = method.invoke(source);
                return toDouble(value);
            } catch (ReflectiveOperationException | SecurityException ignored) {
                return null;
            }
        }

        private static Double numberFromField(final Object source, final String name) {
            Class<?> current = source.getClass();
            while (current != null) {
                try {
                    final Field field = current.getDeclaredField(name);
                    field.setAccessible(true);
                    final Object value = field.get(source);
                    return toDouble(value);
                } catch (ReflectiveOperationException | SecurityException ignored) {
                    current = current.getSuperclass();
                }
            }
            return null;
        }

        private static Double toDouble(final Object value) {
            if (value instanceof Number number) {
                return Double.valueOf(number.doubleValue());
            }
            return null;
        }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
JAVA

log "Replaced DataExporters.java with package-independent implementation."

# Remove stale broken imports if any were left in generated files.
find "$SRC" -name '*.java' -print0 | xargs -0 perl -0pi -e 's/^import com\.devinroyal\.phc\.analysis\.PrimeHarmonicAnalyzer;\n//mg; s/^import com\.devinroyal\.phc\.analysis\.PrimeHarmonicAnalyzer\.HarmonicReport;\n//mg;'

if [[ -x "$ROOT/build.sh" ]]; then
  log "Running build.sh"
  "$ROOT/build.sh"
else
  log "build.sh not executable or missing; compiling directly."
  mkdir -p "$ROOT/build/classes" "$ROOT/dist"
  find "$SRC" -name '*.java' | sort > "$ROOT/build/sources.list"
  javac -Xlint:all -Werror -encoding UTF-8 -d "$ROOT/build/classes" @"$ROOT/build/sources.list"
  MAIN_CLASS="com.devinroyal.phc.cli.PHCMain"
  printf 'Main-Class: %s\n' "$MAIN_CLASS" > "$ROOT/build/manifest.mf"
  jar cfm "$ROOT/dist/phcsystem.jar" "$ROOT/build/manifest.mf" -C "$ROOT/build/classes" .
fi

log "Universal exporter fix completed."
log "Try: java -jar dist/phcsystem.jar export harmonics --csv --out exports/harmonics.csv"
# Copyright © 2026, Devin B. Royal. All rights reserved.
