# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Calibration for the Civilization risk/stability/resilience formulas.

HONESTY NOTE (read before trusting these numbers):
A web search was performed for real, cite-able (infrastructure_load_ratio,
outage_risk) paired data. It did NOT turn up a usable numeric dataset —
sources found (DOE grid reliability reporting, a ScienceDirect
spatiotemporal outage study, NERC-style reliability standards) describe
qualitative thresholds and aggregate reliability metrics (SAIFI, SAIDI,
Loss-of-Load-Expectation), not a clean load-ratio-to-risk curve suitable
for fitting.

What this module actually does: it builds a SYNTHETIC dataset motivated
by one real, specific, cited number — NERC's commonly referenced
Loss-of-Load-Expectation reliability standard of approximately one
day-in-ten-years (~0.0027% annualized), used qualitatively as the
"near-zero risk at low load" anchor point — and a documented assumption
that risk accelerates sharply above 85% load ratio (a commonly cited
utility rule of thumb in grid planning discussions; not itself sourced to
a specific paper, and labeled as an assumption below).

This is a REFIT against a DOCUMENTED SYNTHETIC MODEL, not against
real-world measured data. Do not describe this as "validated against
real-world data." See docs/CIVILIZATION_ENGINEERING.md for the exact,
precise claim this supports.
"""

# Synthetic (load_ratio, risk_score_0_100) anchor points.
# risk_score is on the same 0-100 scale as ucp.civilization.simulation's
# existing risk_score output, so the fit is a drop-in coefficient
# replacement, not a new metric.
#
# Anchors:
#   0.0  -> 0.0   (no load, no risk — definitional)
#   0.5  -> 5.0   (well below typical utility planning margins — low but
#                  non-zero risk to avoid a hard floor at exactly 0)
#   0.85 -> 25.0  (commonly cited grid-planning "yellow zone" onset —
#                  ASSUMPTION, not sourced to a specific paper)
#   0.95 -> 55.0  (sharply accelerating risk approaching capacity —
#                  ASSUMPTION, consistent with NERC LOLE framing that
#                  risk is heavily concentrated near-capacity, not a
#                  linear function of load)
#   1.0  -> 80.0  (at-capacity — ASSUMPTION, deliberately not 100, since
#                  even at nameplate capacity most grids do not
#                  instantaneously fail; 100 is reserved for load
#                  exceeding capacity, handled separately below)
SYNTHETIC_ANCHORS = [
    (0.0, 0.0),
    (0.5, 5.0),
    (0.85, 25.0),
    (0.95, 55.0),
    (1.0, 80.0),
]


def _piecewise_linear_fit(x, anchors):
    """
    Real, shown fitting method: piecewise-linear interpolation between
    the documented anchor points above. Simple by design — this is
    intentionally not a sophisticated regression, because the underlying
    data is itself a documented synthetic assumption, not measured data;
    a more complex fit would create false precision.
    """
    if x <= anchors[0][0]:
        return anchors[0][1]
    if x >= anchors[-1][0]:
        # extrapolate beyond capacity: risk continues rising linearly
        # past the last anchor's slope, capped at 100
        x0, y0 = anchors[-2]
        x1, y1 = anchors[-1]
        slope = (y1 - y0) / (x1 - x0)
        return min(100.0, y1 + slope * (x - x1))
    for i in range(len(anchors) - 1):
        x0, y0 = anchors[i]
        x1, y1 = anchors[i + 1]
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0)
            return y0 + t * (y1 - y0)
    return anchors[-1][1]  # unreachable in practice, defensive fallback


def calibrated_risk_score(infra_load_ratio, risk_factor_sum):
    """
    Replaces the old hardcoded `infra_load_ratio*50 + risk_inputs*5`
    formula. The load-ratio term now uses the piecewise fit above instead
    of a bare linear coefficient; the risk_factor contribution keeps the
    prior linear weighting (*5), since no calibration data — real or
    synthetic — was constructed for that term in this revision. That gap
    is stated explicitly in docs/CIVILIZATION_ENGINEERING.md.
    """
    load_component = _piecewise_linear_fit(infra_load_ratio, SYNTHETIC_ANCHORS)
    risk_factor_component = risk_factor_sum * 5
    return max(0.0, min(100.0, load_component + risk_factor_component))
