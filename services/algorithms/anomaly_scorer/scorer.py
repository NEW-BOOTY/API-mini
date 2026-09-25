# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

import sys
import json
from datetime import datetime

def compute_zscore(values):
    if not values:
        return 0.0
    mean = sum(values) / len(values)
    variance = sum((x - mean) ** 2 for x in values) / len(values)
    std = variance ** 0.5 or 1.0
    return [(x - mean) / std for x in values]

def score_anomalies(data):
    scores = compute_zscore([float(x) for x in data])
    anomalies = [{"index": i, "value": v, "zscore": s, "is_anomaly": abs(s) > 2.5} for i, (v, s) in enumerate(zip(data, scores))]
    explanation = f"Detected {sum(1 for a in anomalies if a['is_anomaly'])} anomalies using Z-score."
    return {"anomalies": anomalies, "explanation": explanation, "timestamp": datetime.now().isoformat()}

if __name__ == "__main__":
    input_data = json.loads(sys.stdin.read())
    result = score_anomalies(input_data.get("events", []))
    print(json.dumps(result))
End of file. © 2026 Devin B. Royal. All rights reserved.
