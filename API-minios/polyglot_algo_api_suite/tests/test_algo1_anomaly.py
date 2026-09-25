"""
Copyright © 2026 Devin B. Royal. All Rights Reserved.
Polyglot Algorithm Suite — Algo1 Adaptive Anomaly Scorer Tests
"""
import sys
import os
import types

# Stub numpy if not available
try:
    import numpy as np
except ImportError:
    np_stub = types.ModuleType("numpy")
    np_stub.array = list
    sys.modules["numpy"] = np_stub

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "algorithms", "algo1_adaptive_anomaly"))
from core import AdaptiveAnomalyScorer, run_batch  # noqa: E402


class TestAdaptiveAnomalyScorer:
    def test_initial_state(self):
        s = AdaptiveAnomalyScorer(window=10, z_thresh=3.0)
        assert s.ewma is None
        assert s.ewvar is None

    def test_first_update_returns_no_anomaly(self):
        s = AdaptiveAnomalyScorer()
        result = s.update(1.0)
        assert result["is_anomaly"] is False
        assert result["score"] == 0.0

    def test_consistent_stream_no_anomalies(self):
        s = AdaptiveAnomalyScorer(window=20, z_thresh=3.0)
        results = [s.update(1.0) for _ in range(50)]
        anomalies = [r for r in results if r["is_anomaly"]]
        assert len(anomalies) == 0

    def test_extreme_spike_detected(self):
        s = AdaptiveAnomalyScorer(window=20, z_thresh=2.0)
        # Warm up
        for _ in range(30):
            s.update(1.0)
        # Inject spike
        result = s.update(1000.0)
        assert result["is_anomaly"] is True
        assert result["score"] > 2.0

    def test_result_keys_present(self):
        s = AdaptiveAnomalyScorer()
        s.update(1.0)
        result = s.update(2.0)
        assert "score" in result
        assert "is_anomaly" in result
        assert "baseline" in result
        assert "z" in result

    def test_score_non_negative(self):
        s = AdaptiveAnomalyScorer(window=10)
        for v in [1.0, 2.0, 3.0, 4.0, 5.0]:
            r = s.update(v)
            assert r["score"] >= 0.0

    def test_baseline_tracks_ewma(self):
        s = AdaptiveAnomalyScorer(window=5)
        for v in [10.0, 10.0, 10.0]:
            s.update(v)
        result = s.update(10.0)
        # Baseline should be near 10
        assert abs(result["baseline"] - 10.0) < 2.0


class TestRunBatch:
    def test_returns_list(self):
        results = run_batch([1.0, 2.0, 3.0, 4.0])
        assert isinstance(results, list)
        assert len(results) == 4

    def test_each_result_has_score(self):
        results = run_batch([1.0, 2.0, 3.0])
        for r in results:
            assert "score" in r

    def test_empty_batch(self):
        results = run_batch([])
        assert results == []

    def test_single_value(self):
        results = run_batch([42.0])
        assert len(results) == 1
        assert results[0]["is_anomaly"] is False

    def test_float_return_types(self):
        results = run_batch([1.0, 2.0, 3.0, 4.0, 5.0])
        for r in results:
            assert isinstance(r["score"], float)
            assert isinstance(r["is_anomaly"], bool)

    def test_anomaly_in_large_spike_batch(self):
        values = [1.0] * 50 + [9999.0]
        results = run_batch(values)
        last = results[-1]
        assert last["is_anomaly"] is True
