# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Builds a topological execution order over tasks using each task's
"depends_on" list. Raises on cycles instead of silently looping forever.
"""
from ..core.errors import ValidationError


def topological_order(tasks):
    by_id = {t["id"]: t for t in tasks}
    visited = {}
    order = []

    def visit(task_id, stack):
        if visited.get(task_id) == "done":
            return
        if visited.get(task_id) == "visiting":
            raise ValidationError(f"cycle detected in task graph at '{task_id}': {stack + [task_id]}")
        visited[task_id] = "visiting"
        for dep in by_id.get(task_id, {}).get("depends_on", []):
            if dep not in by_id:
                raise ValidationError(f"task '{task_id}' depends_on unknown task '{dep}'")
            visit(dep, stack + [task_id])
        visited[task_id] = "done"
        order.append(task_id)

    for t in tasks:
        visit(t["id"], [])
    return order
