# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Entity model for the Reality Fabric."""
from dataclasses import dataclass, field
from typing import Any, Dict


@dataclass
class Entity:
    id: str
    type: str
    attributes: Dict[str, Any] = field(default_factory=dict)

    @classmethod
    def from_dict(cls, d):
        return cls(id=d["id"], type=d["type"], attributes=dict(d.get("attributes", {})))

    def to_dict(self):
        return {"id": self.id, "type": self.type, "attributes": self.attributes}
