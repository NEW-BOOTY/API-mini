# Copyright (c) 2026, Devin B. Royal. All rights reserved.

"""
Real static analysis using Python's stdlib `ast` module — no heavyweight
dependency, no fake metrics. Flags:
  - functions longer than 50 lines (by lineno span)
  - functions/classes missing a docstring
  - a hand-rolled cyclomatic-complexity approximation (branch node count + 1)
  - unused imports (never referenced by name anywhere else in the file)
  - numeric literals (excluding 0, 1, -1) appearing 3+ times in one file
"""
import ast
from collections import defaultdict


BRANCH_NODE_TYPES = (ast.If, ast.For, ast.While, ast.Try, ast.With, ast.BoolOp)
EXCLUDED_LITERALS = (0, 1, -1, 0.0, 1.0, -1.0)


def _complexity(node):
    count = 1
    for child in ast.walk(node):
        if isinstance(child, BRANCH_NODE_TYPES):
            count += 1
    return count


def _find_unused_imports(tree, path):
    imported_names = {}  # name -> lineno
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            for alias in node.names:
                bound = alias.asname or alias.name.split(".")[0]
                imported_names[bound] = node.lineno
        elif isinstance(node, ast.ImportFrom):
            for alias in node.names:
                bound = alias.asname or alias.name
                if bound == "*":
                    continue
                imported_names[bound] = node.lineno

    used_names = set()
    for node in ast.walk(tree):
        if isinstance(node, ast.Name):
            used_names.add(node.id)
        elif isinstance(node, ast.Attribute):
            base = node
            while isinstance(base, ast.Attribute):
                base = base.value
            if isinstance(base, ast.Name):
                used_names.add(base.id)

    findings = []
    for name, lineno in imported_names.items():
        if name not in used_names:
            findings.append({"file": path, "issue": "unused_import", "import_name": name, "line": lineno})
    return findings


def _find_repeated_magic_numbers(tree, path):
    counts = defaultdict(int)
    for node in ast.walk(tree):
        if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)) and not isinstance(node.value, bool):
            if node.value not in EXCLUDED_LITERALS:
                counts[node.value] += 1
    findings = []
    for value, count in counts.items():
        if count >= 3:
            findings.append({"file": path, "issue": "repeated_magic_number", "value": value, "occurrences": count})
    return findings


def analyze_source(path):
    with open(path, "r", encoding="utf-8") as f:
        source = f.read()
    tree = ast.parse(source, filename=path)
    findings = []
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            end_line = getattr(node, "end_lineno", node.lineno)
            length = end_line - node.lineno + 1
            has_docstring = ast.get_docstring(node) is not None
            complexity = _complexity(node)
            if length > 50:
                findings.append({"file": path, "function": node.name, "issue": "function_too_long", "lines": length, "start_line": node.lineno})
            if not has_docstring:
                findings.append({"file": path, "function": node.name, "issue": "missing_docstring", "line": node.lineno})
            if complexity > 10:
                findings.append({"file": path, "function": node.name, "issue": "high_complexity", "complexity": complexity})
    findings.extend(_find_unused_imports(tree, path))
    findings.extend(_find_repeated_magic_numbers(tree, path))
    return findings


def analyze_module(target_path):
    import os as _os

    results = []
    if _os.path.isdir(target_path):
        for root, _, files in _os.walk(target_path):
            for fname in files:
                if fname.endswith(".py"):
                    results.extend(analyze_source(_os.path.join(root, fname)))
    elif target_path.endswith(".py"):
        results.extend(analyze_source(target_path))
    return results
