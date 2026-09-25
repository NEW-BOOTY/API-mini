# Copyright (c) Devin B. Royal. All rights reserved.
"""
Self-Healing Proxy + Zero-Trust Security + Universal Gateway
--------------------------------------------------------------
A single HTTP server that:
  * Reverse-proxies to UPSTREAM_URL, rewriting broken payloads on 400/404
    responses (Pillar 2).
  * Applies sliding-window rate limiting and BOLA anomaly detection to
    every connection before it reaches the proxy logic (Pillar 3).
  * Exposes /gateway, a protocol-translation endpoint that maps a
    standardized envelope to REST or gRPC-style JSON (Pillar 4).
  * Exposes /admin/api/status for the dashboard, and serves the
    dashboard itself at /admin.
  * Logs every handled request to data/proxy_traffic.jsonl for the
    discovery engine to consume.
"""
import json
import os
import re
import time
import threading
import collections
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(BASE_DIR, "data")
DASHBOARD_DIR = os.path.join(BASE_DIR, "dashboard")
os.makedirs(DATA_DIR, exist_ok=True)

TRAFFIC_LOG = os.path.join(DATA_DIR, "proxy_traffic.jsonl")
THREAT_LOG = os.path.join(DATA_DIR, "threat_log.jsonl")
HEALING_LOG = os.path.join(DATA_DIR, "healing_log.jsonl")

UPSTREAM_URL = os.environ.get("UPSTREAM_URL", "http://localhost:9000")
LISTEN_PORT = int(os.environ.get("PROXY_PORT", "8080"))
ANTHROPIC_API_KEY = os.environ.get("ANTHROPIC_API_KEY", "").strip()

_log_lock = threading.Lock()


def append_jsonl(path, record):
    record["ts"] = datetime.now(timezone.utc).isoformat()
    with _log_lock:
        with open(path, "a") as f:
            f.write(json.dumps(record) + "\n")


# --------------------------- Zero-Trust Security ----------------------------

class SecurityMonitor:
    """Sliding-window rate limiting + BOLA (Broken Object-Level
    Authorization) heuristic detection, keyed per client IP."""

    WINDOW_SECONDS = 10.0
    RATE_THRESHOLD = 40          # requests per WINDOW_SECONDS before throttling
    BOLA_ID_PATTERN = re.compile(r"/(\d+)(?:/|$|\?)")
    BOLA_SEQUENCE_LEN = 6        # consecutive strictly-increasing IDs to flag
    BOLA_SEQUENCE_WINDOW = 5.0   # seconds within which the sequence must occur

    def __init__(self):
        self._request_times = collections.defaultdict(collections.deque)
        self._resource_id_history = collections.defaultdict(collections.deque)
        self._blocked_until = {}
        self._lock = threading.Lock()

    def _prune(self, dq, now, window):
        while dq and now - dq[0] > window:
            dq.popleft()

    def check(self, client_ip, path):
        now = time.time()
        with self._lock:
            if client_ip in self._blocked_until:
                if now < self._blocked_until[client_ip]:
                    return False, "rate_limited_active_block"
                del self._blocked_until[client_ip]

            times = self._request_times[client_ip]
            times.append(now)
            self._prune(times, now, self.WINDOW_SECONDS)
            moving_avg_rate = len(times) / self.WINDOW_SECONDS

            if moving_avg_rate * self.WINDOW_SECONDS > self.RATE_THRESHOLD:
                self._blocked_until[client_ip] = now + 30.0
                append_jsonl(THREAT_LOG, {
                    "client_ip": client_ip, "path": path,
                    "type": "rate_anomaly",
                    "moving_avg_per_window": round(moving_avg_rate * self.WINDOW_SECONDS, 2),
                })
                return False, "rate_anomaly"

            id_match = self.BOLA_ID_PATTERN.search(path)
            if id_match:
                rid = int(id_match.group(1))
                hist = self._resource_id_history[client_ip]
                hist.append((now, rid))
                self._prune_pairs(hist, now, self.BOLA_SEQUENCE_WINDOW)

                if len(hist) >= self.BOLA_SEQUENCE_LEN:
                    ids = [r for _, r in hist]
                    recent = ids[-self.BOLA_SEQUENCE_LEN:]
                    is_increasing = all(
                        recent[i + 1] - recent[i] == 1 for i in range(len(recent) - 1)
                    )
                    if is_increasing:
                        self._blocked_until[client_ip] = now + 60.0
                        append_jsonl(THREAT_LOG, {
                            "client_ip": client_ip, "path": path,
                            "type": "bola_enumeration_suspected",
                            "id_sequence": recent,
                        })
                        return False, "bola_suspected"

            return True, None

    def _prune_pairs(self, dq, now, window):
        while dq and now - dq[0][0] > window:
            dq.popleft()


security = SecurityMonitor()

# ---------------------------- Self-Healing Proxy -----------------------------

FIELD_SYNONYMS = {
    "user_id": ["userId", "id", "uid"],
    "userId": ["user_id", "id", "uid"],
    "email": ["email_address", "emailAddress"],
    "email_address": ["email", "emailAddress"],
    "name": ["full_name", "fullName", "username"],
    "full_name": ["name", "fullName"],
    "amount": ["value", "total", "price"],
    "created_at": ["createdAt", "timestamp", "created"],
    "createdAt": ["created_at", "timestamp"],
}


def deterministic_remap(payload: dict) -> dict:
    """Real fallback repair algorithm: for every key in the payload that
    might have been renamed upstream, emit a version of the payload with
    each key's known synonyms also present, so a strict-schema upstream
    that expects an alternate field name will find it."""
    if not isinstance(payload, dict):
        return payload
    remapped = dict(payload)
    for key, value in list(payload.items()):
        for synonym in FIELD_SYNONYMS.get(key, []):
            remapped.setdefault(synonym, value)
    return remapped


def llm_repair(payload: dict, error_body: str) -> dict:
    """Calls the Anthropic Messages API to repair a payload that the
    upstream rejected. Falls back to deterministic_remap on any failure
    (missing key, network error, bad response) so the proxy never hangs
    waiting on an external call."""
    if not ANTHROPIC_API_KEY:
        return deterministic_remap(payload)

    prompt = (
        "An upstream API rejected this JSON payload with the error below. "
        "Return ONLY a corrected JSON object (no prose, no markdown fences) "
        "that is likely to satisfy the upstream schema.\n\n"
        f"Original payload: {json.dumps(payload)}\n"
        f"Upstream error: {error_body[:500]}\n"
    )
    body = json.dumps({
        "model": "claude-sonnet-4-6",
        "max_tokens": 1000,
        "messages": [{"role": "user", "content": prompt}],
    }).encode()

    req = Request(
        "https://api.anthropic.com/v1/messages",
        data=body,
        headers={
            "Content-Type": "application/json",
            "x-api-key": ANTHROPIC_API_KEY,
            "anthropic-version": "2023-06-01",
        },
        method="POST",
    )
    try:
        with urlopen(req, timeout=8) as resp:
            data = json.loads(resp.read().decode())
        text = "".join(
            block.get("text", "") for block in data.get("content", [])
            if block.get("type") == "text"
        ).strip()
        text = re.sub(r"^```(json)?|```$", "", text.strip(), flags=re.MULTILINE).strip()
        return json.loads(text)
    except Exception:
        return deterministic_remap(payload)


def forward_to_upstream(method, path, headers, body_bytes):
    url = UPSTREAM_URL.rstrip("/") + path
    fwd_headers = {k: v for k, v in headers.items() if k.lower() not in ("host", "content-length")}
    req = Request(url, data=body_bytes if body_bytes else None, headers=fwd_headers, method=method)
    try:
        with urlopen(req, timeout=8) as resp:
            return resp.status, resp.read(), dict(resp.headers)
    except HTTPError as e:
        return e.code, e.read(), dict(e.headers or {})
    except URLError as e:
        return 502, json.dumps({"error": "upstream_unreachable", "detail": str(e.reason)}).encode(), {}


# ------------------------------ Gateway (Pillar 4) ----------------------------

def translate_to_grpc_json(std_payload: dict) -> dict:
    return {
        "grpc_envelope": {
            "service": std_payload.get("service", "UnknownService"),
            "method": std_payload.get("action", "UnknownMethod"),
            "request": std_payload.get("data", {}),
            "metadata": {"encoding": "grpc-json", "translated_by": "universal_gateway"},
        }
    }


def translate_to_rest(std_payload: dict) -> dict:
    return {
        "method": std_payload.get("http_method", "POST"),
        "path": std_payload.get("path", "/" + std_payload.get("action", "resource")),
        "body": std_payload.get("data", {}),
    }


# --------------------------------- HTTP handler --------------------------------

class ControlPlaneHandler(BaseHTTPRequestHandler):
    server_version = "AutonomousControlPlane/1.0"

    def log_message(self, fmt, *args):
        pass  # suppress default stderr logging; we log structured JSON instead

    def _send_json(self, status, obj, extra_headers=None):
        body = json.dumps(obj).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        for k, v in (extra_headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def _read_body(self):
        length = int(self.headers.get("Content-Length", 0) or 0)
        return self.rfile.read(length) if length else b""

    def _client_ip(self):
        return self.client_address[0]

    def _log_traffic(self, method, path, headers, body_bytes):
        snippet = body_bytes[:200].decode(errors="replace") if body_bytes else ""
        is_graphql = path.rstrip("/").endswith("graphql") or b'"query"' in (body_bytes or b"")
        append_jsonl(TRAFFIC_LOG, {
            "method": method, "path": path,
            "headers": dict(headers), "body_snippet": snippet,
            "graphql": is_graphql,
        })

    def _security_gate(self, path):
        allowed, reason = security.check(self._client_ip(), path)
        if not allowed:
            self._send_json(429, {"error": "blocked_by_zero_trust_engine", "reason": reason})
            return False
        return True

    def do_GET(self):
        if self.path == "/admin" or self.path == "/admin/":
            self._serve_dashboard()
            return
        if self.path == "/admin/api/status":
            self._serve_status()
            return
        self._handle_proxied("GET")

    def do_POST(self):
        if self.path == "/gateway":
            self._handle_gateway()
            return
        self._handle_proxied("POST")

    def do_PUT(self):
        self._handle_proxied("PUT")

    def do_PATCH(self):
        self._handle_proxied("PATCH")

    def do_DELETE(self):
        self._handle_proxied("DELETE")

    def _serve_dashboard(self):
        index_path = os.path.join(DASHBOARD_DIR, "index.html")
        try:
            with open(index_path, "rb") as f:
                body = f.read()
            self.send_response(200)
            self.send_header("Content-Type", "text/html")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except OSError:
            self._send_json(404, {"error": "dashboard_not_found"})

    def _serve_status(self):
        inventory_path = os.path.join(DATA_DIR, "inventory.json")
        inventory = {}
        if os.path.exists(inventory_path):
            try:
                with open(inventory_path) as f:
                    inventory = json.load(f)
            except (OSError, json.JSONDecodeError):
                pass

        def tail_jsonl(path, n=50):
            if not os.path.exists(path):
                return []
            with open(path) as f:
                lines = f.readlines()[-n:]
            out = []
            for line in lines:
                try:
                    out.append(json.loads(line))
                except json.JSONDecodeError:
                    continue
            return out

        self._send_json(200, {
            "inventory": inventory,
            "threats": tail_jsonl(THREAT_LOG),
            "healing_events": tail_jsonl(HEALING_LOG),
            "generated_at": datetime.now(timezone.utc).isoformat(),
        })

    def _handle_gateway(self):
        if not self._security_gate(self.path):
            return
        body_bytes = self._read_body()
        try:
            std_payload = json.loads(body_bytes.decode() or "{}")
        except json.JSONDecodeError:
            self._send_json(400, {"error": "invalid_json"})
            return

        protocol = std_payload.get("protocol", "rest").lower()
        if protocol == "grpc":
            translated = translate_to_grpc_json(std_payload)
        else:
            translated = translate_to_rest(std_payload)

        self._log_traffic("POST", "/gateway", self.headers, body_bytes)
        self._send_json(200, {"protocol": protocol, "translated": translated})

    def _handle_proxied(self, method):
        if not self._security_gate(self.path):
            return

        body_bytes = self._read_body()
        self._log_traffic(method, self.path, self.headers, body_bytes)

        status, resp_body, resp_headers = forward_to_upstream(
            method, self.path, dict(self.headers), body_bytes
        )

        if status in (400, 404) and body_bytes:
            try:
                original_payload = json.loads(body_bytes.decode())
            except (json.JSONDecodeError, UnicodeDecodeError):
                original_payload = None

            if original_payload is not None:
                error_text = resp_body.decode(errors="replace") if resp_body else ""
                repaired = llm_repair(original_payload, error_text)
                repaired_bytes = json.dumps(repaired).encode()

                retry_status, retry_body, retry_headers = forward_to_upstream(
                    method, self.path, dict(self.headers), repaired_bytes
                )
                append_jsonl(HEALING_LOG, {
                    "path": self.path, "original_status": status,
                    "retry_status": retry_status,
                    "used_llm": bool(ANTHROPIC_API_KEY),
                    "success": retry_status < 400,
                })
                if retry_status < 400:
                    status, resp_body, resp_headers = retry_status, retry_body, retry_headers

        self.send_response(status)
        content_type = resp_headers.get("Content-Type", "application/json")
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(resp_body)))
        self.end_headers()
        self.wfile.write(resp_body)


def run():
    server = ThreadingHTTPServer(("0.0.0.0", LISTEN_PORT), ControlPlaneHandler)
    print(f"[proxy] Autonomous API Control Plane listening on :{LISTEN_PORT}")
    print(f"[proxy] Forwarding upstream to {UPSTREAM_URL}")
    print(f"[proxy] Dashboard: http://localhost:{LISTEN_PORT}/admin")
    server.serve_forever()


if __name__ == "__main__":
    run()
