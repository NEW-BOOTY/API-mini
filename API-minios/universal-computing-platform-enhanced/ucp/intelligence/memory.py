# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Simple JSON-backed memory scoped to a run. No external store required."""
from ..core.filesystem import read_json, write_json_atomic
import os


class RunMemory:
    def __init__(self, path="data/intelligence_memory.json"):
        self.path = path
        self._data = {}
        if os.path.exists(path):
            self._data = read_json(path)

    def get(self, key, default=None):
        return self._data.get(key, default)

    def set(self, key, value):
        self._data[key] = value
        write_json_atomic(self.path, self._data)
