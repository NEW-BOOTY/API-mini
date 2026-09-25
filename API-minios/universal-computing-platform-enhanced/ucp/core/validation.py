# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Minimal, dependency-free JSON-shape validator.
Not a full JSON Schema implementation; validates required fields, types,
and basic constraints sufficient for the Reality Fabric schema. If the
`jsonschema` package becomes available in the environment, swap it in here
without changing the calling code (validate_reality_doc signature is stable).
"""
from .errors import ValidationError


def require_type(value, expected_type, context):
    if not isinstance(value, expected_type):
        raise ValidationError(f"{context} must be {expected_type.__name__}")


def require_unique(values, context):
    seen = set()
    duplicates = []
    for value in values:
        if value in seen and value not in duplicates:
            duplicates.append(value)
        seen.add(value)
    if duplicates:
        raise ValidationError(f"{context} contains duplicate identifiers: {duplicates}")


def require_fields(doc, fields, context="document"):
    missing = [f for f in fields if f not in doc]
    if missing:
        raise ValidationError(f"{context} missing required fields: {missing}")


def validate_reality_doc(doc):
    require_type(doc, dict, "reality document")
    require_fields(doc, ["name", "entities", "systems"], context="reality document")
    require_type(doc["name"], str, "reality document name")
    if not isinstance(doc["entities"], list) or len(doc["entities"]) == 0:
        raise ValidationError("reality document 'entities' must be a non-empty list")
    require_unique([ent.get("id") for ent in doc["entities"] if isinstance(ent, dict)], "entities")
    for i, ent in enumerate(doc["entities"]):
        require_type(ent, dict, f"entities[{i}]")
        require_fields(ent, ["id", "type", "attributes"], context=f"entities[{i}]")
        require_type(ent["id"], str, f"entities[{i}].id")
        require_type(ent["type"], str, f"entities[{i}].type")
        if not isinstance(ent["attributes"], dict):
            raise ValidationError(f"entities[{i}].attributes must be an object")
    if not isinstance(doc["systems"], list):
        raise ValidationError("reality document 'systems' must be a list")
    require_unique([sysdef.get("id") for sysdef in doc["systems"] if isinstance(sysdef, dict)], "systems")
    for i, sysdef in enumerate(doc["systems"]):
        require_type(sysdef, dict, f"systems[{i}]")
        require_fields(sysdef, ["id", "type", "rules"], context=f"systems[{i}]")
        require_type(sysdef["id"], str, f"systems[{i}].id")
        require_type(sysdef["type"], str, f"systems[{i}].type")
        require_type(sysdef["rules"], list, f"systems[{i}].rules")
    for i, c in enumerate(doc.get("constraints", [])):
        require_fields(c, ["id", "expression"], context=f"constraints[{i}]")
    return True
