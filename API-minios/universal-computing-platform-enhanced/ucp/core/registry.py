# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Capability registry: what is implemented vs. planned vs. not available."""

CAPABILITIES = {
    "reality_fabric": "implemented",
    "intelligence_composition": "implemented",
    "autonomous_evolution": "implemented",
    "compute_abstraction": "implemented",
    "civilization_engineering": "implemented",
    "universal_trust": "implemented",
    "knowledge_genome": "implemented",
    "api_server": "implemented_if_fastapi_installed",
    "web_dashboard": "implemented_requires_local_http_server",
}


def status(name):
    return CAPABILITIES.get(name, "unknown")
