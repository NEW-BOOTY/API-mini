#!/usr/bin/env python3
# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

"""Flask API wrapper for the meta-algorithm generator."""

import os
import json
from flask import Flask, request, jsonify
from generator import random_spec, generate_stub_code

app = Flask(__name__)
LICENSE_FILE = os.path.join(os.environ.get("SUITE_ROOT", "."), "config", "license.key")

def check_license():
    key = os.environ.get("LICENSE_KEY", "") or request.headers.get("License-Key", "")
    if not key:
        return False, "Missing LICENSE_KEY"
    try:
        with open(LICENSE_FILE) as f:
            valid = f.read().strip()
    except FileNotFoundError:
        return False, "License file not found"
    return key == valid, None if key == valid else "Invalid key"

@app.before_request
def enforce():
    if request.endpoint == "health":
        return
    ok, msg = check_license()
    if not ok:
        return jsonify({"error": msg}), 403

@app.route("/health", methods=["GET"])
def health():
    return jsonify({"status": "ok"})

@app.route("/generate", methods=["POST"])
def generate():
    data = request.get_json(silent=True) or {}
    seed = data.get("seed", None)
    generate_stubs = data.get("generate_stubs", False)
    output_dir = data.get("output_dir", "/tmp/meta_generated")
    spec = random_spec(seed)
    if generate_stubs:
        generate_stub_code(spec, output_dir)
    return jsonify({"spec": spec, "output_dir": output_dir})

if __name__ == "__main__":
    from waitress import serve
    port = int(os.environ.get("PORT", 5007))
    print(f"Meta-algorithm API on port {port}")
    serve(app, host="0.0.0.0", port=port)
# End of file. © 2026 Devin B. Royal. All rights reserved.
