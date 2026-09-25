# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Checks the fitted piecewise curve against its own documented anchor
points (not external data — none was found; see calibration.py's honesty
note). This confirms the fit function reproduces its stated calibration
points exactly and interpolates monotonically between them, which is
what "refit and shown" means for a synthetic model: the code matches the
documented assumptions, nothing more is claimed.
"""
from ucp.civilization.calibration import calibrated_risk_score, _piecewise_linear_fit, SYNTHETIC_ANCHORS


def test_fit_reproduces_documented_anchor_points_exactly():
    for load_ratio, expected_risk in SYNTHETIC_ANCHORS:
        got = _piecewise_linear_fit(load_ratio, SYNTHETIC_ANCHORS)
        assert abs(got - expected_risk) < 0.01, f"anchor {load_ratio} expected {expected_risk} got {got}"


def test_fit_is_monotonically_increasing():
    xs = [i / 100 for i in range(0, 101)]
    ys = [_piecewise_linear_fit(x, SYNTHETIC_ANCHORS) for x in xs]
    assert all(ys[i] <= ys[i + 1] + 1e-9 for i in range(len(ys) - 1))


def test_extrapolation_beyond_capacity_caps_at_100():
    got = _piecewise_linear_fit(1.5, SYNTHETIC_ANCHORS)
    assert got <= 100.0


def test_calibrated_risk_score_includes_risk_factor_term():
    low = calibrated_risk_score(0.5, risk_factor_sum=0)
    high = calibrated_risk_score(0.5, risk_factor_sum=5)
    assert high > low
    assert high - low == 25.0  # risk_factor term is still linear *5, unchanged/uncalibrated
