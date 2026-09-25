# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

from http.server import HTTPServer, BaseHTTPRequestHandler
import json
import os
import sys
sys.path.append(os.path.join(os.path.dirname(__file__), '..'))
from algorithms.retention_planner.planner import plan_retention

class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        if os.getenv("LICENSE_KEY") != "DEVIN-ROYAL-PRO-2026-VALID":
            self.send_response(403)
            self.end_headers()
            return
        length = int(self.headers.get('Content-Length', 0))
        data = json.loads(self.rfile.read(length).decode())
        result = plan_retention(data.get("logs", []))
        self.send_response(200)
        self.send_header('Content-type', 'application/json')
        self.end_headers()
        self.wfile.write(json.dumps(result).encode())

if __name__ == "__main__":
    port = 8084
    print(f"Retention Planner API on http://localhost:{port}")
    HTTPServer(('', port), Handler).serve_forever()
End of file. © 2026 Devin B. Royal. All rights reserved.
