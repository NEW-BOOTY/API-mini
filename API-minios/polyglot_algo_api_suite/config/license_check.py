# Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
import os
from functools import wraps
from flask import request, jsonify

VALID_KEYS = set(os.getenv("LICENSE_KEY", "dev-key-12345").split(","))

def require_license(f):
    @wraps(f)
    def decorated(*args, **kwargs):
        key = request.headers.get("X-License-Key") or request.args.get("license_key")
        if key not in VALID_KEYS:
            return jsonify({"error": "Invalid or missing LICENSE_KEY", "code": 401}), 401
        return f(*args, **kwargs)
    return decorated
# End of file. © 2026 Devin B. Royal. All rights reserved.
