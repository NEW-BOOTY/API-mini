# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Append-only audit log. One JSON line per command."""
import json
import os
import time


def append_audit(command, outcome, path="receipts/audit_log.jsonl"):
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path, "a", encoding="utf-8") as f:
        f.write(json.dumps({"ts": time.time(), "command": command, "outcome": outcome}) + "\n")
