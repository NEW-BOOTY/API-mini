import numpy as np
from Self-Healing_Security_Algorithms.anomaly_detector import anomaly_detector
events = [{"id": i, "value": np.random.normal(0, 1) if i != 50 else 5.0} for i in range(100)]
model = anomaly_detector(events, window_size=10, threshold=3.0)
print("Model:", model)
