<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Civilization Engineering Framework

Built on top of the Reality Fabric engine rather than forking it (see
ARCHITECTURE.md). A civilization document is a Reality document with
`"domain": "civilization"` and entities of type `population`, `economy`,
`infrastructure`, and `risk_factor`.

## Calibration status — read this before trusting any score

`risk_score`'s load-ratio component is now a piecewise-linear fit against
a dataset in `ucp/civilization/calibration.py`. **That dataset is
synthetic, not real-world measured data.** A web search was performed
looking for a real, cite-able (infrastructure_load_ratio, outage_risk)
paired dataset; it surfaced qualitative reliability standards (NERC-style
Loss-of-Load-Expectation framing, DOE grid reliability reporting, SAIFI/
SAIDI metrics) but no numeric curve suitable for fitting. The five anchor
points used (0.0→0, 0.5→5, 0.85→25, 0.95→55, 1.0→80, all on a 0-100
scale) are documented assumptions, motivated qualitatively by NERC's
commonly cited ~day-in-ten-years reliability target and a commonly
repeated grid-planning rule of thumb that risk accelerates above ~85%
load — not derived from a specific measured dataset. See
`ucp/civilization/calibration.py` for the exact anchor points and the
reasoning behind each one.

**What this means practically:**
- `risk_score`'s shape (near-zero at low load, accelerating sharply above
  ~85%) reflects a real, commonly-cited qualitative pattern in grid
  reliability discussions.
- The *specific numbers* (25.0 at 0.85, 55.0 at 0.95, etc.) are not
  independently verified against measured outage data. Do not present
  `risk_score`'s output as a scientifically validated probability.
- The `risk_factor_sum * 5` term, and the `stability_score` /
  `resilience_score` formulas, remain completely uncalibrated — no
  dataset, real or synthetic, was built for them in this revision. They
  are exactly as illustrative as before.
- Population and economic dynamics are not modeled against any external
  data at all; only the infrastructure-load-to-risk relationship was
  touched by this calibration pass.

If you need this for a real decision, treat it as an interpretable
heuristic with a documented rationale, not a validated predictive model.

## Documented formulas
```
risk_score          = piecewise_linear_fit(infra_load_ratio, SYNTHETIC_ANCHORS)
                       + sum(risk_factor.severity) * 5   [uncalibrated]
stability_score      = 100 - risk_score
resilience_score     = clamp(0,100, (1 - infra_load_ratio) * 100)   [uncalibrated]
```

Run: `ucp simulate examples/city.civilization.json --steps 365`. The
report's `civilization_metrics.calibration_anchors_used` field echoes the
exact anchor points used, so every run is self-documenting about which
assumptions produced its numbers.
