#!/usr/bin/env bash
# Copyright © 2026, Devin B. Royal. All rights reserved.
set -Eeuo pipefail
IFS=$'\n\t'

log(){ printf '[PHC-PHASE2-HOTFIX] %s\n' "$*"; }
fail(){ printf '[PHC-PHASE2-HOTFIX][ERROR] %s\n' "$*" >&2; exit 1; }

ROOT="$(pwd)"
[[ -d "$ROOT/src/main/java/com/devinroyal/phc" ]] || fail "Run this from the PHCSystem root directory."
[[ -f "$ROOT/src/main/java/com/devinroyal/phc/export/DataExporters.java" ]] || fail "DataExporters.java not found. Run phc_phase2_enterprise_upgrade.sh first."

BACKUP="$ROOT/.phc_phase2_exporter_hotfix_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$BACKUP"
cp "$ROOT/src/main/java/com/devinroyal/phc/export/DataExporters.java" "$BACKUP/DataExporters.java.bak"
log "Backup created: $BACKUP"

cat > "$ROOT/src/main/java/com/devinroyal/phc/export/DataExporters.java" <<'JAVA'
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
package com.devinroyal.phc.export;

import com.devinroyal.phc.analysis.PrimeHarmonicAnalyzer;
import com.devinroyal.phc.analysis.PrimeHarmonicAnalyzer.HarmonicReport;

import java.io.IOException;
import java.io.PrintWriter;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Locale;

public final class DataExporters {
    private DataExporters() {
    }

    public static void exportHarmonicsCsv(final Path output, final int limit, final double start, final double end, final double step) throws IOException {
        validateExportArgs(output, limit, start, end, step);
        Files.createDirectories(output.toAbsolutePath().getParent() == null ? Path.of(".") : output.toAbsolutePath().getParent());
        final PrimeHarmonicAnalyzer analyzer = new PrimeHarmonicAnalyzer();
        try (PrintWriter writer = new PrintWriter(Files.newBufferedWriter(output, StandardCharsets.UTF_8))) {
            writer.println("t,signal,energy,primeCount,dominantPrimeEstimate");
            for (double t = start; t <= end + 1.0e-12; t += step) {
                final HarmonicReport report = analyzer.analyze(limit, t);
                writer.printf(Locale.ROOT, "%.12f,%.12f,%.12f,%d,%d%n",
                        t,
                        report.signal,
                        report.energy,
                        report.primeCount,
                        estimateDominantPrime(limit, t));
            }
        }
    }

    public static void exportHarmonicsJson(final Path output, final int limit, final double start, final double end, final double step) throws IOException {
        validateExportArgs(output, limit, start, end, step);
        Files.createDirectories(output.toAbsolutePath().getParent() == null ? Path.of(".") : output.toAbsolutePath().getParent());
        final PrimeHarmonicAnalyzer analyzer = new PrimeHarmonicAnalyzer();
        try (PrintWriter writer = new PrintWriter(Files.newBufferedWriter(output, StandardCharsets.UTF_8))) {
            writer.println("[");
            boolean first = true;
            for (double t = start; t <= end + 1.0e-12; t += step) {
                final HarmonicReport report = analyzer.analyze(limit, t);
                if (!first) {
                    writer.println(",");
                }
                writer.printf(Locale.ROOT,
                        "  {\"t\":%.12f,\"signal\":%.12f,\"energy\":%.12f,\"primeCount\":%d,\"dominantPrimeEstimate\":%d}",
                        t,
                        report.signal,
                        report.energy,
                        report.primeCount,
                        estimateDominantPrime(limit, t));
                first = false;
            }
            writer.println();
            writer.println("]");
        }
    }

    private static int estimateDominantPrime(final int limit, final double t) {
        final int[] candidatePrimes = {2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47};
        int bestPrime = 2;
        double bestMagnitude = Double.NEGATIVE_INFINITY;
        for (final int prime : candidatePrimes) {
            if (prime > limit) {
                break;
            }
            final double magnitude = Math.abs(Math.cos(t * Math.log(prime)) / Math.sqrt(prime));
            if (magnitude > bestMagnitude) {
                bestMagnitude = magnitude;
                bestPrime = prime;
            }
        }
        return bestPrime;
    }

    private static void validateExportArgs(final Path output, final int limit, final double start, final double end, final double step) {
        if (output == null) {
            throw new IllegalArgumentException("Output path is required.");
        }
        if (limit < 2) {
            throw new IllegalArgumentException("Prime limit must be >= 2.");
        }
        if (!Double.isFinite(start) || !Double.isFinite(end) || !Double.isFinite(step)) {
            throw new IllegalArgumentException("Export range values must be finite.");
        }
        if (step <= 0.0d) {
            throw new IllegalArgumentException("Export step must be positive.");
        }
        if (end < start) {
            throw new IllegalArgumentException("Export end must be >= start.");
        }
    }
}
/*
 * Copyright © 2026 Devin B. Royal.
 * All Rights Reserved.
 */
JAVA

if [[ -x "$ROOT/build.sh" ]]; then
  log "Running existing build.sh"
  "$ROOT/build.sh"
elif [[ -x "$ROOT/scripts/build.sh" ]]; then
  log "Running scripts/build.sh"
  "$ROOT/scripts/build.sh"
else
  log "No build script found; compiling Java sources directly."
  mkdir -p "$ROOT/build/classes" "$ROOT/dist"
  find "$ROOT/src/main/java" -name '*.java' | sort > "$ROOT/build/sources.txt"
  javac -Xlint:all -Werror -d "$ROOT/build/classes" @"$ROOT/build/sources.txt"
  jar --create --file "$ROOT/dist/phcsystem.jar" --main-class com.devinroyal.phc.PHCSystem -C "$ROOT/build/classes" .
fi

log "Hotfix complete. Try: java -jar dist/phcsystem.jar export harmonics --csv --out exports/harmonics.csv"
# Copyright © 2026, Devin B. Royal. All rights reserved.
