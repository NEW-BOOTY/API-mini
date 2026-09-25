# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Real local resource detection — no fabricated capability claims."""
import os


def cpu_count():
    return os.cpu_count() or 1
