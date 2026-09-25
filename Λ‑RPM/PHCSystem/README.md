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
