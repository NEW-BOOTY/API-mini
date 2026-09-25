# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Minimal config loader. Reads .env if present, without external deps."""
import os


def load_env(path=".env"):
    values = {}
    if os.path.exists(path):
        with open(path, "r", encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                values[k.strip()] = v.strip()
    for k, v in values.items():
        os.environ.setdefault(k, v)
    return values


LOG_LEVEL = os.environ.get("UCP_LOG_LEVEL", "INFO")
