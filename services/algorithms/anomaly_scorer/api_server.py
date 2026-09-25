# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

"""Flask API wrapper for the Adaptive Anomaly Scorer."""

import os
import sys
import json
from flask import Flask, request, jsonify
from anomaly_scorer import process_stream

app = Flask(__name__)

LICENSE_FILE = os.path.join(os.environ.get("SUITE_ROOT", "."), "config", "license.key")

def check_license():
    api_key = os.environ.get("LICENSE_KEY", "")
    if not api_key:
        return False, "Missing LICENSE_KEY"
    try:
        with open(LICENSE_FILE) as f:
            valid = f.read().strip()
    except FileNotFoundError:
        return False, "License file not found"
    if api_key != valid:
        return False, "Invalid license key"
    return True, "OK"

@app.before_request
def enforce_license():
    if request.endpoint == "health":
        return
    ok, msg = check_license()
    if not ok:
        return jsonify({"error": msg}), 403

@app.route("/health", methods=["GET"])
def health():
    return jsonify({"status": "healthy"})

@app.route("/score", methods=["POST"])
def score():
    data = request.get_json(force=True)
    sensitivity = request.args.get("sensitivity", 10, type=int)
    if isinstance(data, dict):
        data = [data]
    result = process_stream(data, sensitivity)
    return jsonify(result)

if __name__ == "__main__":
    port = int(os.environ.get("PORT", 5001))
    app.run(host="0.0.0.0", port=port)

# End of file. © 2026 Devin B. Royal. All rights reserved.
