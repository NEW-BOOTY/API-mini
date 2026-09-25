# Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
import numpy as np
from collections import deque

class AdaptiveAnomalyScorer:
    def __init__(self, window=128, z_thresh=3.5):
        self.window = window
        self.z_thresh = z_thresh
        self.buffer = deque(maxlen=window)
        self.ewma = None
        self.ewvar = None
        self.alpha = 2/(window+1)

    def update(self, value: float):
        self.buffer.append(value)
        if self.ewma is None:
            self.ewma = value
            self.ewvar = 0.0
        else:
            delta = value - self.ewma
            self.ewma += self.alpha * delta
            self.ewvar = (1 - self.alpha) * (self.ewvar + self.alpha * delta * delta)
        return self.score(value)

    def score(self, value: float):
        if self.ewvar <= 1e-9:
            return {"score": 0.0, "is_anomaly": False, "baseline": self.ewma}
        z = (value - self.ewma) / (self.ewvar ** 0.5)
        return {
            "score": float(abs(z)),
            "is_anomaly": abs(z) > self.z_thresh,
            "baseline": float(self.ewma),
            "z": float(z)
        }

def run_batch(values):
    scorer = AdaptiveAnomalyScorer()
    return [scorer.update(v) for v in values]
# End of file. © 2026 Devin B. Royal. All rights reserved.
