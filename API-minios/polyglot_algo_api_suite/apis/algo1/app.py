# Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
import sys, os
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), '../../')))
from flask import Flask, request, jsonify
from algorithms.algo1_adaptive_anomaly.core import AdaptiveAnomalyScorer
from config.license_check import require_license

app = Flask(__name__)
scorer = AdaptiveAnomalyScorer()

@app.post("/anomaly/score")
@require_license
def score():
    data = request.get_json()
    value = float(data.get("value"))
    result = scorer.update(value)
    return jsonify(result)

@app.post("/anomaly/batch")
@require_license
def batch():
    data = request.get_json()
    values = data.get("values", [])
    from algorithms.algo1_adaptive_anomaly.core import run_batch
    return jsonify({"results": run_batch(values)})

if __name__ == "__main__":
    app.run(port=8001, host="0.0.0.0")
# End of file. © 2026 Devin B. Royal. All rights reserved.
