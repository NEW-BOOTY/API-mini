# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Local deterministic intelligence node.
No ML model dependency. A node "specializes_in" a list of task types and
scores its own fitness for a task by keyword overlap between the task's
"keywords" field and the node's specialty keywords — simple, explicit,
inspectable, and reproducible (same input -> same output, always).
"""
from dataclasses import dataclass, field
from typing import Any, Dict, List


@dataclass
class IntelligenceNode:
    id: str
    specializes_in: List[str] = field(default_factory=list)
    keywords: List[str] = field(default_factory=list)

    @classmethod
    def from_dict(cls, d):
        return cls(
            id=d["id"],
            specializes_in=list(d.get("specializes_in", [])),
            keywords=[k.lower() for k in d.get("keywords", [])],
        )

    def fitness_for(self, task):
        if task.get("type") not in self.specializes_in:
            return 0.0
        task_keywords = {k.lower() for k in task.get("keywords", [])}
        if not task_keywords or not self.keywords:
            return 0.3  # baseline: specializes in the type but no keyword signal
        overlap = task_keywords.intersection(self.keywords)
        return round(0.3 + 0.7 * (len(overlap) / max(1, len(task_keywords))), 4)

    def propose(self, task):
        fitness = self.fitness_for(task)
        recommended = "proceed" if fitness >= 0.5 else "defer"
        return {
            "node_id": self.id,
            "task_id": task["id"],
            "confidence": fitness,
            "recommended_action": recommended,
            "reasoning": (
                f"node '{self.id}' specializes in {self.specializes_in}; "
                f"task type '{task.get('type')}' fitness={fitness}"
            ),
        }
