# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

import json
import pathlib
import subprocess
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from license_guard import validate_license

BIN = ROOT / "build" / "impact_estimator"

class Handler(BaseHTTPRequestHandler):
    def _send(self, code, body):
        data = json.dumps(body, indent=2).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        if self.path != "/v1/ripple/impact":
            return self._send(404, {"error": "not_found"})
        if not validate_license(self.headers.get("X-License-Key")):
            return self._send(401, {"error": "missing_or_invalid_license_key"})
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length)
        if not BIN.exists():
            return self._send(503, {"error": "cpp_binary_not_built"})
        proc = subprocess.run([str(BIN)], input=body, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self._send(200 if proc.returncode == 0 else 500, json.loads(proc.stdout or b'{"error":"execution_failed"}'))

if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 8106), Handler).serve_forever()

# End of file. © 2026 Devin B. Royal. All rights reserved.
