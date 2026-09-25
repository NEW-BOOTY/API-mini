# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

import json
import pathlib
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "algorithms" / "aegis_anomaly_python"))
from license_guard import validate_license
from aegis_anomaly import score

class Handler(BaseHTTPRequestHandler):
    def _send(self, code, body):
        data = json.dumps(body, indent=2).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        if self.path != "/v1/aegis/anomaly":
            return self._send(404, {"error": "not_found"})
        if not validate_license(self.headers.get("X-License-Key")):
            return self._send(401, {"error": "missing_or_invalid_license_key"})
        try:
            length = int(self.headers.get("Content-Length", "0"))
            payload = json.loads(self.rfile.read(length) or b"{}")
            self._send(200, score(payload))
        except Exception as exc:
            self._send(400, {"error": str(exc)})

if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 8101), Handler).serve_forever()

# End of file. © 2026 Devin B. Royal. All rights reserved.
