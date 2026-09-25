# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Knowledge unit model."""
from dataclasses import dataclass, field
from typing import Any, Dict, List


@dataclass
class KnowledgeUnit:
    id: str
    subject: str
    claim: str
    assertion: Any
    evidence: List[Dict[str, Any]] = field(default_factory=list)
    confidence: float = 0.5
    parents: List[str] = field(default_factory=list)

    @classmethod
    def from_dict(cls, d):
        return cls(
            id=d["id"],
            subject=d["subject"],
            claim=d["claim"],
            assertion=d.get("assertion"),
            evidence=list(d.get("evidence", [])),
            confidence=float(d.get("confidence", 0.5)),
            parents=list(d.get("parents", [])),
        )

    def to_dict(self):
        return {
            "id": self.id, "subject": self.subject, "claim": self.claim,
            "assertion": self.assertion, "evidence": self.evidence,
            "confidence": self.confidence, "parents": self.parents,
        }
