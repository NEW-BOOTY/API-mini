# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

from http.server import HTTPServer, BaseHTTPRequestHandler
import json
import sys
import os
sys.path.append(os.path.dirname(os.path.dirname(__file__)))
from algorithms.anomaly_scorer.scorer import score_anomalies

class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        if os.getenv("LICENSE_KEY") != "DEVIN-ROYAL-PRO-2026-VALID":
            self.send_response(403)
            self.end_headers()
            self.wfile.write(b'{"error": "License required"}')
            return
        length = int(self.headers['Content-Length'])
        data = json.loads(self.rfile.read(length).decode())
        result = score_anomalies(data.get("events", []))
        self.send_response(200)
        self.send_header('Content-type', 'application/json')
        self.end_headers()
        self.wfile.write(json.dumps(result).encode())

if __name__ == "__main__":
    port = 8081
    print(f"Anomaly Scorer API running on http://localhost:{port}")
    HTTPServer(('', port), Handler).serve_forever()
End of file. © 2026 Devin B. Royal. All rights reserved.
