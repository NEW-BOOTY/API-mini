# Copyright (c) 2026, Devin B. Royal. All rights reserved.

from ..evolution.analyzer import analyze_module
from ..evolution.safety import is_mutation_safe


def run():
    findings = analyze_module("ucp/reality")
    safe, _ = is_mutation_safe("ucp/core/filesystem.py")
    unsafe_blocked = safe is False
    return {"layer": "evolution", "passed": isinstance(findings, list) and unsafe_blocked, "detail": {"finding_count": len(findings)}}
