# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
System model: a system owns a set of rules applied each simulation step.
Supported rule kinds (deliberately small and explicit — no eval() of
arbitrary user expressions, per security requirements):
  - "increment": add a delta to a numeric attribute, clamped to [min, max]
  - "consume":   subtract a resource attribute on an entity type, floor at 0
  - "threshold_flag": set a boolean attribute when a numeric attribute
                       crosses a threshold
"""
from dataclasses import dataclass, field
from typing import Any, Dict, List


@dataclass
class System:
    id: str
    type: str
    rules: List[Dict[str, Any]] = field(default_factory=list)

    @classmethod
    def from_dict(cls, d):
        return cls(id=d["id"], type=d["type"], rules=list(d.get("rules", [])))

    def apply(self, entities_by_type, warnings):
        for rule in self.rules:
            kind = rule.get("kind")
            target_type = rule.get("target_type")
            attr = rule.get("attribute")
            targets = entities_by_type.get(target_type, [])
            if kind == "increment":
                delta = rule.get("delta", 0)
                lo = rule.get("min", float("-inf"))
                hi = rule.get("max", float("inf"))
                for e in targets:
                    if attr in e.attributes and isinstance(e.attributes[attr], (int, float)):
                        e.attributes[attr] = max(lo, min(hi, e.attributes[attr] + delta))
            elif kind == "consume":
                amount = rule.get("amount", 0)
                for e in targets:
                    if attr in e.attributes and isinstance(e.attributes[attr], (int, float)):
                        e.attributes[attr] = max(0, e.attributes[attr] - amount)
            elif kind == "threshold_flag":
                threshold = rule.get("threshold", 0)
                flag_name = rule.get("flag", "flagged")
                for e in targets:
                    val = e.attributes.get(attr)
                    if isinstance(val, (int, float)):
                        e.attributes[flag_name] = val >= threshold
            else:
                warnings.append(f"system {self.id}: unknown rule kind '{kind}' skipped")
