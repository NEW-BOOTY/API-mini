# Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
import sys, os
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), '../../')))
from flask import Flask, request, jsonify
from algorithms.meta_generator.generator import gen_spec, write_stub
from config.license_check import require_license

app = Flask(__name__)

@app.post("/meta/generate")
@require_license
def generate():
    spec = gen_spec()
    out = write_stub(spec, f"generated/{spec['algorithm_name']}")
    return jsonify({"spec": spec, "path": out})

if __name__ == "__main__":
    app.run(port=8000, host="0.0.0.0")
# End of file. © 2026 Devin B. Royal. All rights reserved.
