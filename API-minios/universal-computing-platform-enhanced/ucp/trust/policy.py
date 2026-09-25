# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Deny-by-default policy engine. A document is denied unless it explicitly
passes every rule."""


def evaluate(doc, schema_valid):
    rules = []
    rules.append(("has_name", "name" in doc))
    rules.append(("schema_valid", schema_valid))
    rules.append(("non_empty_entities", isinstance(doc.get("entities"), list) and len(doc.get("entities", [])) > 0))
    passed = all(ok for _, ok in rules)
    return {"decision": "allow" if passed else "deny", "rules": [{"rule": r, "passed": ok} for r, ok in rules]}
