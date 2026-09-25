# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

"""Adaptive anomaly scorer using exponential moving average and dynamic z-score."""

import json
import sys
import math
from typing import List, Dict, Any

class AnomalyScorer:
    def __init__(self, window: int = 10, threshold: float = 2.5):
        self.window = window
        self.threshold = threshold
        self.values = []
        self.ema = None
        self.emvar = None
        self.alpha = 2 / (window + 1)

    def score(self, value: float) -> Dict[str, Any]:
        self.values.append(value)
        if self.ema is None:
            self.ema = value
            self.emvar = 0.0
            zscore = 0.0
        else:
            delta = value - self.ema
            self.ema += self.alpha * delta
            self.emvar = (1 - self.alpha) * (self.emvar + self.alpha * delta * delta)
            std = math.sqrt(self.emvar) if self.emvar > 0 else 1e-10
            zscore = delta / std

        is_anomaly = abs(zscore) > self.threshold
        explanation = (
            f"z-score={zscore:.2f}, threshold={self.threshold}"
            if is_anomaly else "normal"
        )
        return {
            "value": value,
            "ema": round(self.ema, 4),
            "zscore": round(zscore, 4),
            "anomaly": is_anomaly,
            "explanation": explanation
        }

def process_stream(events: List[Dict], sensitivity: int = 10) -> List[Dict]:
    scorer = AnomalyScorer(window=sensitivity, threshold=2.5)
    results = []
    for evt in events:
        if "value" not in evt:
            continue
        res = scorer.score(evt["value"])
        evt["anomaly_score"] = res
        results.append(evt)
    return results

if __name__ == "__main__":
    raw = sys.stdin.read()
    events = json.loads(raw)
    sensitivity = int(sys.argv[1]) if len(sys.argv) > 1 else 10
    output = process_stream(events, sensitivity)
    json.dump(output, sys.stdout, indent=2)

# End of file. © 2026 Devin B. Royal. All rights reserved.
