# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Compiles a validated reality document into a RealityModel + a simulation plan."""
from ..core.validation import validate_reality_doc
from .model import RealityModel


def compile_reality(doc):
    validate_reality_doc(doc)
    model = RealityModel.from_doc(doc)
    plan = {
        "name": model.name,
        "entity_count": len(model.entities),
        "system_count": len(model.systems),
        "constraint_count": len(model.constraints),
        "systems_order": [s.id for s in model.systems],
    }
    return model, plan
