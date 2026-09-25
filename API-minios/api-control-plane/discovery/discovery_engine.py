# Copyright (c) Devin B. Royal. All rights reserved.
"""
Autonomous Discovery Engine
----------------------------
Passively sniffs loopback traffic, extracts HTTP/REST/GraphQL request
lines and headers, and maintains a live JSON inventory of observed API
endpoints. Requires root/CAP_NET_RAW for raw capture (this is a real
constraint of packet sniffing, not a script limitation).

If raw capture is unavailable (no privileges), falls back to reading
proxy-observed traffic from data/proxy_traffic.jsonl, which the proxy
server writes for every request it handles. This keeps discovery
functional even without root.
"""
import json
import os
import re
import sys
import time
import threading
from datetime import datetime, timezone

DATA_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "data")
INVENTORY_PATH = os.path.join(DATA_DIR, "inventory.json")
PROXY_TRAFFIC_PATH = os.path.join(DATA_DIR, "proxy_traffic.jsonl")

os.makedirs(DATA_DIR, exist_ok=True)

HTTP_REQUEST_LINE = re.compile(
    rb"^(GET|POST|PUT|PATCH|DELETE|HEAD|OPTIONS)\s+(\S+)\s+HTTP/\d\.\d",
    re.MULTILINE,
)
HEADER_LINE = re.compile(rb"^([A-Za-z0-9\-]+):\s*(.+)$", re.MULTILINE)
GRAPHQL_OP = re.compile(rb'"(query|mutation|subscription)"')

_lock = threading.Lock()


def _load_inventory():
    if os.path.exists(INVENTORY_PATH):
        try:
            with open(INVENTORY_PATH, "r") as f:
                return json.load(f)
        except (json.JSONDecodeError, OSError):
            pass
    return {}


def _save_inventory(inv):
    tmp_path = INVENTORY_PATH + ".tmp"
    with open(tmp_path, "w") as f:
        json.dump(inv, f, indent=2)
    os.replace(tmp_path, INVENTORY_PATH)


def record_endpoint(method, path, headers, body_snippet, is_graphql=False):
    with _lock:
        inv = _load_inventory()
        key = f"{method} {path}"
        entry = inv.get(key, {
            "method": method,
            "path": path,
            "first_seen": datetime.now(timezone.utc).isoformat(),
            "hit_count": 0,
            "graphql": False,
            "sample_headers": {},
        })
        entry["hit_count"] += 1
        entry["last_seen"] = datetime.now(timezone.utc).isoformat()
        entry["graphql"] = entry["graphql"] or is_graphql
        for k, v in headers.items():
            entry["sample_headers"][k] = v
        inv[key] = entry
        _save_inventory(inv)


def parse_http_blob(raw_bytes):
    match = HTTP_REQUEST_LINE.search(raw_bytes)
    if not match:
        return None
    method = match.group(1).decode(errors="replace")
    path = match.group(2).decode(errors="replace")
    headers = {}
    for hmatch in HEADER_LINE.finditer(raw_bytes):
        hname = hmatch.group(1).decode(errors="replace")
        hval = hmatch.group(2).decode(errors="replace").strip()
        headers[hname] = hval
    is_graphql = bool(GRAPHQL_OP.search(raw_bytes)) or path.rstrip("/").endswith("graphql")
    return method, path, headers, is_graphql


def sniff_with_scapy(iface="lo", ports=(80, 8080, 8000, 5000, 9000)):
    from scapy.all import sniff, TCP, Raw, IP

    print(f"[discovery] scapy sniffing on iface={iface} ports={ports}")

    def on_packet(pkt):
        if pkt.haslayer(TCP) and pkt.haslayer(Raw):
            tcp_layer = pkt[TCP]
            if tcp_layer.dport not in ports and tcp_layer.sport not in ports:
                return
            payload = bytes(pkt[Raw].load)
            parsed = parse_http_blob(payload)
            if parsed:
                method, path, headers, is_graphql = parsed
                record_endpoint(method, path, headers, payload[:200], is_graphql)
                print(f"[discovery] observed {method} {path}")

    bpf_filter = " or ".join(f"tcp port {p}" for p in ports)
    sniff(iface=iface, filter=bpf_filter, prn=on_packet, store=False)


def tail_proxy_traffic():
    """Fallback discovery source: the proxy logs every request it handles
    to data/proxy_traffic.jsonl. We tail that file and build the same
    inventory from it. This runs unconditionally alongside sniffing so
    discovery never depends solely on raw-socket privileges."""
    print("[discovery] tailing proxy traffic log as a supplementary source")
    last_size = 0
    while True:
        try:
            if os.path.exists(PROXY_TRAFFIC_PATH):
                with open(PROXY_TRAFFIC_PATH, "r") as f:
                    f.seek(last_size)
                    new_lines = f.readlines()
                    last_size = f.tell()
                for line in new_lines:
                    line = line.strip()
                    if not line:
                        continue
                    try:
                        rec = json.loads(line)
                    except json.JSONDecodeError:
                        continue
                    record_endpoint(
                        rec.get("method", "GET"),
                        rec.get("path", "/"),
                        rec.get("headers", {}),
                        rec.get("body_snippet", ""),
                        rec.get("graphql", False),
                    )
        except OSError:
            pass
        time.sleep(1.0)


def main():
    tail_thread = threading.Thread(target=tail_proxy_traffic, daemon=True)
    tail_thread.start()

    try:
        sniff_with_scapy()
    except PermissionError:
        print("[discovery] insufficient privileges for raw capture (need root/CAP_NET_RAW).")
        print("[discovery] continuing with proxy-traffic-log discovery only.")
        while True:
            time.sleep(3600)
    except ImportError:
        print("[discovery] scapy not available; continuing with proxy-traffic-log discovery only.")
        while True:
            time.sleep(3600)
    except Exception as exc:
        print(f"[discovery] sniff loop ended ({exc}); continuing with proxy-traffic-log discovery only.")
        while True:
            time.sleep(3600)


if __name__ == "__main__":
    main()
