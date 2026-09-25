# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
# License: Proprietary. No redistribution without explicit permission.
# ---
from __future__ import annotations
from typing import Dict, Any, List, Tuple
import json
import operator

OPS = {
    "eq": operator.eq,
    "gt": operator.gt,
    "lt": operator.lt,
    "absent": lambda v, _: v is None,
    "contains_any": lambda v, vals: bool(set(v or []) & set(vals or [])),
    "in": lambda v, vals: v in (vals or []),
}

def get_field(d: Dict[str, Any], path: str):
    cur = d
    for part in path.split("."):
        if isinstance(cur, dict) and part in cur:
            cur = cur[part]
        else:
            return None
    return cur

def load_registry(path: str) -> Dict[str, Any]:
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)

def evaluate(asset: Dict[str, Any], context: Dict[str, Any], registry: Dict[str, Any]) -> Tuple[Dict[str, Any], List[str]]:
    violations = {}
    actions = []

    applies_list = registry.get("applies_if", [])
    applies = True
    for cond in applies_list:
        v = get_field({"asset": asset, "context": context}, cond["field"])
        op = OPS.get(cond["operator"])
        if op:
            if cond["operator"] == "in":
                if not op(v, cond.get("value", [])):
                    applies = False
            else:
                if not op(v, cond.get("value")):
                    applies = False
    if not applies:
        return violations, actions

    for pol in registry.get("policies", []):
        for rule in pol.get("rules", []):
            v = get_field({"asset": asset, "context": context}, rule["field"])
            op = OPS.get(rule["operator"])
            if op and op(v, rule.get("value")):
                rid = pol["id"]
                violations[rid] = {"policy": pol["name"], "rule": rule, "weight": rule.get("weight", 0.1), "action": rule.get("action")}
                actions.append(rule.get("action"))
    return violations, actions
