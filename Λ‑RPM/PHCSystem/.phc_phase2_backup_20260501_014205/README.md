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
