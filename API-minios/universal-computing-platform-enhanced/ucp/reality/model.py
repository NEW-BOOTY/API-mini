# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""In-memory Reality model assembled from a validated JSON document."""
from dataclasses import dataclass, field
from typing import Any, Dict, List
from .entities import Entity
from .systems import System


@dataclass
class RealityModel:
    name: str
    entities: List[Entity] = field(default_factory=list)
    systems: List[System] = field(default_factory=list)
    constraints: List[Dict[str, Any]] = field(default_factory=list)

    @classmethod
    def from_doc(cls, doc):
        entities = [Entity.from_dict(e) for e in doc["entities"]]
        systems = [System.from_dict(s) for s in doc.get("systems", [])]
        constraints = list(doc.get("constraints", []))
        return cls(name=doc["name"], entities=entities, systems=systems, constraints=constraints)

    def entities_by_type(self):
        out = {}
        for e in self.entities:
            out.setdefault(e.type, []).append(e)
        return out

    def check_invariants(self):
        """
        Supported constraint kind: "min_max" on an attribute across all
        entities of a type. Returns a list of violation dicts (empty if none).
        """
        violations = []
        by_type = self.entities_by_type()
        for c in self.constraints:
            kind = c.get("kind", "min_max")
            attr = c.get("attribute")
            target_type = c.get("target_type")
            if kind != "min_max" or not attr or not target_type:
                continue
            lo = c.get("min", float("-inf"))
            hi = c.get("max", float("inf"))
            for e in by_type.get(target_type, []):
                val = e.attributes.get(attr)
                if isinstance(val, (int, float)) and not (lo <= val <= hi):
                    violations.append(
                        {
                            "constraint_id": c["id"],
                            "entity_id": e.id,
                            "attribute": attr,
                            "value": val,
                            "min": lo,
                            "max": hi,
                        }
                    )
        return violations
