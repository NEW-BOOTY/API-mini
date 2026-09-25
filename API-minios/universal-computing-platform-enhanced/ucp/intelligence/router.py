# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""Routes a task to every node whose specialization matches the task type."""


def route(task, nodes):
    matches = [n for n in nodes if task.get("type") in n.specializes_in]
    return matches
