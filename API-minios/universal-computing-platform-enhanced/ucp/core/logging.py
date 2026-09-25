# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Structured JSON-line logger. No external dependency."""
import json
import sys
import time


class Logger:
    def __init__(self, level="INFO"):
        self.level = level

    def _emit(self, level, msg, **fields):
        record = {"ts": time.time(), "level": level, "msg": msg}
        record.update(fields)
        print(json.dumps(record), file=sys.stderr)

    def info(self, msg, **fields):
        self._emit("INFO", msg, **fields)

    def warn(self, msg, **fields):
        self._emit("WARN", msg, **fields)

    def error(self, msg, **fields):
        self._emit("ERROR", msg, **fields)


log = Logger()
