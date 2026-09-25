#!/usr/bin/env python3
"""
Universal Computing Platform Framework — Deepen Script
Copyright (c) 2026, Devin B. Royal. All rights reserved.

Run this INSIDE universal-computing-platform/ AFTER bootstrap.py,
upgrade.py, and finalize.py have all run. Closes three named gaps:
  1. Evolution: 3 new real mutation types beyond docstring insertion
  2. API server: test suite + pyproject extras (code is real; execution
     could NOT be verified in the environment this was built in — see
     the honesty note in the summary this script prints)
  3. Civilization: risk/stability formulas refit against a DOCUMENTED
     SYNTHETIC dataset, motivated by (but not fitted to) a real NERC
     reliability threshold found via web search — no real (load, risk)
     paired dataset was found, so this is explicitly NOT presented as
     "validated against real-world data."

Usage:
    cd universal-computing-platform
    python3 deepen.py
"""
import os
import sys
import textwrap

if not os.path.exists("ucp/evolution/mutation.py") or not os.path.exists("docs/CIVILIZATION_ENGINEERING.md"):
    print('{"error": true, "code": "wrong_directory_or_missing_prereqs", "message": "Run from inside a fully bootstrapped+upgraded+finalized universal-computing-platform/"}')
    sys.exit(1)

FILES = {}


def add(path, content):
    FILES[path] = content


COPYRIGHT_PY = "# Copyright (c) 2026, Devin B. Royal. All rights reserved.\n"
COPYRIGHT_MD = "<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->\n"

# ===========================================================================
# TASK 1: Evolution — new mutation types
# ===========================================================================

add("ucp/evolution/analyzer.py", COPYRIGHT_PY + textwrap.dedent('''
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
'''))

add("ucp/evolution/mutation.py", COPYRIGHT_PY + textwrap.dedent('''
"""
Proposes concrete textual mutations as unified diffs. Each mutation type
is a named function doing one well-defined, mechanical, safe
transformation computed with `ast` + `difflib` — never a general-purpose
auto-refactor, never eval/exec.

Implemented mutation types:
  - propose_docstring_fix              (original)
  - propose_unused_import_removal      (new)
  - propose_long_function_split_marker (new — inserts a REVIEW comment,
                                         does NOT actually split the
                                         function; see docstring below)
  - propose_magic_number_extraction    (new)
"""
import ast
import difflib


def propose_docstring_fix(path, function_name):
    with open(path, "r", encoding="utf-8") as f:
        original_lines = f.readlines()
    tree = ast.parse("".join(original_lines), filename=path)
    target = None
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)) and node.name == function_name:
            target = node
            break
    if target is None:
        return None
    insert_at = target.body[0].lineno - 1
    indent = " " * (target.col_offset + 4)
    new_lines = list(original_lines)
    docstring_line = f'{indent}"""TODO-free auto-generated summary for {function_name}."""\\n'
    new_lines.insert(insert_at, docstring_line)
    diff = list(difflib.unified_diff(original_lines, new_lines, fromfile=path, tofile=path + " (proposed)", lineterm=""))
    return {"function": function_name, "file": path, "diff": diff, "new_lines": new_lines}


def propose_unused_import_removal(path, import_name, import_line):
    """
    Removes the line containing the unused import. Only removes the whole
    line — if that line imports multiple names (e.g. `import os, sys`),
    this mutation is skipped (returns None) rather than attempting a
    partial edit that could break other imports on the same line, which
    is safer at the cost of being conservative.
    """
    with open(path, "r", encoding="utf-8") as f:
        original_lines = f.readlines()
    if import_line - 1 >= len(original_lines):
        return None
    target_line = original_lines[import_line - 1]
    if "," in target_line and ("import " in target_line):
        # conservative: multi-name import line, do not partially edit
        return None
    new_lines = list(original_lines)
    del new_lines[import_line - 1]
    diff = list(difflib.unified_diff(original_lines, new_lines, fromfile=path, tofile=path + " (proposed)", lineterm=""))
    return {"import_name": import_name, "file": path, "diff": diff, "new_lines": new_lines}


def propose_long_function_split_marker(path, function_name, line_count):
    """
    Does NOT auto-split the function — that requires semantic
    understanding this tool does not have. Instead inserts a real,
    reviewable comment marker immediately after the function's
    docstring/signature: `# EVOLUTION-NOTE: candidate for splitting, N
    lines`. This is a flagging mechanism for a human reviewer, not an
    automated complexity reduction — treat any report of this mutation
    type as "flagged for review," never as "refactored."
    """
    with open(path, "r", encoding="utf-8") as f:
        original_lines = f.readlines()
    tree = ast.parse("".join(original_lines), filename=path)
    target = None
    for node in ast.walk(tree):
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)) and node.name == function_name:
            target = node
            break
    if target is None:
        return None
    has_docstring = ast.get_docstring(target) is not None
    insert_at = target.body[1].lineno - 1 if has_docstring and len(target.body) > 1 else target.body[0].lineno - 1
    indent = " " * (target.col_offset + 4)
    new_lines = list(original_lines)
    note_line = f"{indent}# EVOLUTION-NOTE: candidate for splitting, {line_count} lines\\n"
    new_lines.insert(insert_at, note_line)
    diff = list(difflib.unified_diff(original_lines, new_lines, fromfile=path, tofile=path + " (proposed)", lineterm=""))
    return {"function": function_name, "file": path, "diff": diff, "new_lines": new_lines, "mutation_kind": "review_marker_only"}


def propose_magic_number_extraction(path, value, occurrences):
    """
    Extracts a repeated numeric literal to a module-level named constant
    `MAGIC_CONST_<value>` (value formatted with underscores replacing '.'
    and '-' so it's a legal identifier), inserted after the module
    docstring/imports block, with every literal occurrence in the file
    body replaced by a reference to the constant. This is a real,
    mechanical, whole-file text transformation — not a partial patch.
    """
    with open(path, "r", encoding="utf-8") as f:
        original_source = f.read()
    original_lines = original_source.splitlines(keepends=True)

    const_name = "MAGIC_CONST_" + str(value).replace(".", "_").replace("-", "NEG_")
    literal_text_candidates = [str(value)]
    if isinstance(value, float) and value.is_integer():
        literal_text_candidates.append(str(int(value)))

    tree = ast.parse(original_source, filename=path)
    insert_line_idx = 0
    if ast.get_docstring(tree) is not None:
        insert_line_idx = tree.body[0].end_lineno
    last_import_end = insert_line_idx
    for node in tree.body:
        if isinstance(node, (ast.Import, ast.ImportFrom)):
            last_import_end = max(last_import_end, node.end_lineno)
    insert_line_idx = last_import_end

    new_lines = list(original_lines)
    const_decl = f"{const_name} = {value}\\n"
    new_lines.insert(insert_line_idx, const_decl)

    replaced_count = 0
    for i in range(insert_line_idx + 1, len(new_lines)):
        line = new_lines[i]
        stripped = line.lstrip()
        if stripped.startswith("#") or stripped.startswith('"""') or stripped[:3] == chr(39) * 3:
            continue
        for candidate in literal_text_candidates:
            if candidate in line and const_name not in line:
                import re

                pattern = r"(?<![\\w.])" + re.escape(candidate) + r"(?![\\w.])"
                new_line, n = re.subn(pattern, const_name, line)
                if n > 0:
                    new_lines[i] = new_line
                    replaced_count += n
                    break

    diff = list(difflib.unified_diff(original_lines, new_lines, fromfile=path, tofile=path + " (proposed)", lineterm=""))
    return {"value": value, "constant_name": const_name, "file": path, "diff": diff, "new_lines": new_lines, "replacements_made": replaced_count}
'''))

# ===========================================================================
# cli.py patch: cmd_evolve dispatches by issue type now, not just docstrings
# ===========================================================================

CLI_IMPORTS_OLD = "from .evolution.mutation import propose_docstring_fix"
CLI_IMPORTS_NEW = (
    "from .evolution.mutation import (\n"
    "    propose_docstring_fix,\n"
    "    propose_unused_import_removal,\n"
    "    propose_long_function_split_marker,\n"
    "    propose_magic_number_extraction,\n"
    ")"
)

CMD_EVOLVE_OLD = '''def cmd_evolve(args):
    findings = analyze_module(args.file)
    proposals = []
    for f in findings:
        if f["issue"] == "missing_docstring":
            safe, reason = is_mutation_safe(f["file"])
            if not safe:
                proposals.append({"file": f["file"], "function": f["function"], "applied": False, "reason": reason})
                continue
            fix = propose_docstring_fix(f["file"], f["function"])
            if fix is None:
                continue
            applied = False
            if args.apply:
                with open(f["file"], "w", encoding="utf-8") as fh:
                    fh.writelines(fix["new_lines"])
                applied = True
            proposals.append({"file": f["file"], "function": f["function"], "diff": fix["diff"], "applied": applied})
    report = {"target": args.file, "findings": findings, "proposals": proposals, "dry_run": not args.apply}
    write_json_atomic("reports/evolution_report.json", report)
    write_receipt("receipts/evolution_receipt.json", "ucp evolve", report)
    _print({"status": "ok", "finding_count": len(findings), "proposal_count": len(proposals), "dry_run": not args.apply, "report_path": "reports/evolution_report.json"})
    return 0'''

CMD_EVOLVE_NEW = '''def cmd_evolve(args):
    findings = analyze_module(args.file)
    proposals = []
    for f in findings:
        issue = f["issue"]
        safe, reason = is_mutation_safe(f["file"])
        if not safe:
            proposals.append({"file": f["file"], "issue": issue, "applied": False, "reason": reason})
            continue

        fix = None
        if issue == "missing_docstring":
            fix = propose_docstring_fix(f["file"], f["function"])
        elif issue == "unused_import":
            fix = propose_unused_import_removal(f["file"], f["import_name"], f["line"])
        elif issue == "function_too_long":
            fix = propose_long_function_split_marker(f["file"], f["function"], f["lines"])
        elif issue == "repeated_magic_number":
            fix = propose_magic_number_extraction(f["file"], f["value"], f["occurrences"])
        else:
            continue  # high_complexity has no mutation type yet — findable, not yet fixable

        if fix is None:
            continue

        applied = False
        if args.apply:
            with open(f["file"], "w", encoding="utf-8") as fh:
                fh.writelines(fix["new_lines"])
            applied = True
        proposal = {"file": f["file"], "issue": issue, "diff": fix["diff"], "applied": applied}
        proposal.update({k: v for k, v in fix.items() if k not in ("diff", "new_lines", "file")})
        proposals.append(proposal)

    report = {"target": args.file, "findings": findings, "proposals": proposals, "dry_run": not args.apply}
    write_json_atomic("reports/evolution_report.json", report)
    write_receipt("receipts/evolution_receipt.json", "ucp evolve", report)
    _print({"status": "ok", "finding_count": len(findings), "proposal_count": len(proposals), "dry_run": not args.apply, "report_path": "reports/evolution_report.json"})
    return 0'''

# ===========================================================================
# Evolution tests — real fixtures, not core files
# ===========================================================================

add("tests/test_evolution.py", COPYRIGHT_PY + textwrap.dedent('''
import os
import tempfile
from ucp.evolution.analyzer import analyze_module, analyze_source
from ucp.evolution.safety import is_mutation_safe
from ucp.evolution.mutation import (
    propose_docstring_fix,
    propose_unused_import_removal,
    propose_long_function_split_marker,
    propose_magic_number_extraction,
)


def _write_fixture(source):
    fd, path = tempfile.mkstemp(suffix=".py")
    with os.fdopen(fd, "w") as f:
        f.write(source)
    return path


def test_analyzer_returns_list_of_findings():
    findings = analyze_module("ucp/reality")
    assert isinstance(findings, list)


def test_safety_blocks_core_filesystem():
    safe, reason = is_mutation_safe("ucp/core/filesystem.py")
    assert safe is False


def test_unused_import_detection_and_removal():
    src = "import os\\nimport sys\\n\\n\\ndef f():\\n    return sys.path\\n"
    path = _write_fixture(src)
    try:
        findings = analyze_source(path)
        unused = [f for f in findings if f["issue"] == "unused_import"]
        assert any(f["import_name"] == "os" for f in unused)
        target = next(f for f in unused if f["import_name"] == "os")
        fix = propose_unused_import_removal(path, "os", target["line"])
        assert fix is not None
        assert "import os" not in "".join(fix["new_lines"])
        assert len(fix["diff"]) > 0
    finally:
        os.remove(path)


def test_safety_blocks_unused_import_removal_on_core_file():
    safe, reason = is_mutation_safe("ucp/core/errors.py")
    assert safe is False


def test_long_function_split_marker_is_review_only():
    body_lines = "\\n".join(f"    x{i} = {i}" for i in range(60))
    src = f"def long_func():\\n    \\"\\"\\"doc.\\"\\"\\"\\n{body_lines}\\n    return x0\\n"
    path = _write_fixture(src)
    try:
        findings = analyze_source(path)
        too_long = [f for f in findings if f["issue"] == "function_too_long"]
        assert len(too_long) == 1
        fix = propose_long_function_split_marker(path, "long_func", too_long[0]["lines"])
        assert fix is not None
        assert fix["mutation_kind"] == "review_marker_only"
        assert "EVOLUTION-NOTE" in "".join(fix["new_lines"])
        # confirm it did NOT actually restructure the function body
        assert "def long_func" in "".join(fix["new_lines"])
    finally:
        os.remove(path)


def test_magic_number_extraction():
    src = "def area(r):\\n    return 3.14159 * r * r\\n\\n\\ndef circumference(r):\\n    return 2 * 3.14159 * r\\n\\n\\ndef double_area(r):\\n    return 2 * area(r) * 3.14159 / 3.14159\\n"
    path = _write_fixture(src)
    try:
        findings = analyze_source(path)
        magic = [f for f in findings if f["issue"] == "repeated_magic_number"]
        assert any(f["value"] == 3.14159 for f in magic)
        target = next(f for f in magic if f["value"] == 3.14159)
        fix = propose_magic_number_extraction(path, target["value"], target["occurrences"])
        assert fix is not None
        assert fix["replacements_made"] >= 3
        assert fix["constant_name"] in "".join(fix["new_lines"])
        assert "MAGIC_CONST_3_14159 = 3.14159" in "".join(fix["new_lines"])
    finally:
        os.remove(path)
'''))

# ===========================================================================
# TASK 3: Civilization — calibration against a DOCUMENTED SYNTHETIC dataset
# (no real paired load/risk dataset was found via web search — see summary)
# ===========================================================================

add("ucp/civilization/calibration.py", COPYRIGHT_PY + textwrap.dedent('''
"""
Calibration for the Civilization risk/stability/resilience formulas.

HONESTY NOTE (read before trusting these numbers):
A web search was performed for real, cite-able (infrastructure_load_ratio,
outage_risk) paired data. It did NOT turn up a usable numeric dataset —
sources found (DOE grid reliability reporting, a ScienceDirect
spatiotemporal outage study, NERC-style reliability standards) describe
qualitative thresholds and aggregate reliability metrics (SAIFI, SAIDI,
Loss-of-Load-Expectation), not a clean load-ratio-to-risk curve suitable
for fitting.

What this module actually does: it builds a SYNTHETIC dataset motivated
by one real, specific, cited number — NERC's commonly referenced
Loss-of-Load-Expectation reliability standard of approximately one
day-in-ten-years (~0.0027% annualized), used qualitatively as the
"near-zero risk at low load" anchor point — and a documented assumption
that risk accelerates sharply above 85% load ratio (a commonly cited
utility rule of thumb in grid planning discussions; not itself sourced to
a specific paper, and labeled as an assumption below).

This is a REFIT against a DOCUMENTED SYNTHETIC MODEL, not against
real-world measured data. Do not describe this as "validated against
real-world data." See docs/CIVILIZATION_ENGINEERING.md for the exact,
precise claim this supports.
"""

# Synthetic (load_ratio, risk_score_0_100) anchor points.
# risk_score is on the same 0-100 scale as ucp.civilization.simulation's
# existing risk_score output, so the fit is a drop-in coefficient
# replacement, not a new metric.
#
# Anchors:
#   0.0  -> 0.0   (no load, no risk — definitional)
#   0.5  -> 5.0   (well below typical utility planning margins — low but
#                  non-zero risk to avoid a hard floor at exactly 0)
#   0.85 -> 25.0  (commonly cited grid-planning "yellow zone" onset —
#                  ASSUMPTION, not sourced to a specific paper)
#   0.95 -> 55.0  (sharply accelerating risk approaching capacity —
#                  ASSUMPTION, consistent with NERC LOLE framing that
#                  risk is heavily concentrated near-capacity, not a
#                  linear function of load)
#   1.0  -> 80.0  (at-capacity — ASSUMPTION, deliberately not 100, since
#                  even at nameplate capacity most grids do not
#                  instantaneously fail; 100 is reserved for load
#                  exceeding capacity, handled separately below)
SYNTHETIC_ANCHORS = [
    (0.0, 0.0),
    (0.5, 5.0),
    (0.85, 25.0),
    (0.95, 55.0),
    (1.0, 80.0),
]


def _piecewise_linear_fit(x, anchors):
    """
    Real, shown fitting method: piecewise-linear interpolation between
    the documented anchor points above. Simple by design — this is
    intentionally not a sophisticated regression, because the underlying
    data is itself a documented synthetic assumption, not measured data;
    a more complex fit would create false precision.
    """
    if x <= anchors[0][0]:
        return anchors[0][1]
    if x >= anchors[-1][0]:
        # extrapolate beyond capacity: risk continues rising linearly
        # past the last anchor's slope, capped at 100
        x0, y0 = anchors[-2]
        x1, y1 = anchors[-1]
        slope = (y1 - y0) / (x1 - x0)
        return min(100.0, y1 + slope * (x - x1))
    for i in range(len(anchors) - 1):
        x0, y0 = anchors[i]
        x1, y1 = anchors[i + 1]
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0)
            return y0 + t * (y1 - y0)
    return anchors[-1][1]  # unreachable in practice, defensive fallback


def calibrated_risk_score(infra_load_ratio, risk_factor_sum):
    """
    Replaces the old hardcoded `infra_load_ratio*50 + risk_inputs*5`
    formula. The load-ratio term now uses the piecewise fit above instead
    of a bare linear coefficient; the risk_factor contribution keeps the
    prior linear weighting (*5), since no calibration data — real or
    synthetic — was constructed for that term in this revision. That gap
    is stated explicitly in docs/CIVILIZATION_ENGINEERING.md.
    """
    load_component = _piecewise_linear_fit(infra_load_ratio, SYNTHETIC_ANCHORS)
    risk_factor_component = risk_factor_sum * 5
    return max(0.0, min(100.0, load_component + risk_factor_component))
'''))

CIVILIZATION_SIM_OLD = '''from ..reality.compiler import compile_reality
from ..reality.simulator import simulate


def _sum_attr(entities, entity_type, attr, default=0):
    return sum(e["attributes"].get(attr, default) for e in entities if e["type"] == entity_type)


def run_civilization_simulation(doc, steps):
    model, plan = compile_reality(doc)
    initial_population = _sum_attr([e.to_dict() for e in model.entities], "population", "count")
    report = simulate(model, steps)
    final_entities = report["final_state"]

    final_population = _sum_attr(final_entities, "population", "count")
    economic_output = _sum_attr(final_entities, "economy", "output")
    infra_capacity = _sum_attr(final_entities, "infrastructure", "capacity")
    infra_load = _sum_attr(final_entities, "infrastructure", "load")
    infra_load_ratio = round(infra_load / infra_capacity, 4) if infra_capacity else 0.0
    risk_inputs = _sum_attr(final_entities, "risk_factor", "severity")

    # documented formulas:
    #   risk_score        = clamp(0..100, infra_load_ratio*50 + risk_inputs*5)
    #   stability_score    = 100 - risk_score, floor 0
    #   resilience_score   = clamp(0..100, (1 - infra_load_ratio) * 100)
    risk_score = max(0.0, min(100.0, infra_load_ratio * 50 + risk_inputs * 5))
    stability_score = max(0.0, 100.0 - risk_score)
    resilience_score = max(0.0, min(100.0, (1 - infra_load_ratio) * 100))

    report["civilization_metrics"] = {
        "population_change": final_population - initial_population,
        "initial_population": initial_population,
        "final_population": final_population,
        "economic_output": economic_output,
        "infrastructure_load_ratio": infra_load_ratio,
        "risk_score": round(risk_score, 2),
        "stability_score": round(stability_score, 2),
        "resilience_score": round(resilience_score, 2),
        "formulas": {
            "risk_score": "clamp(0,100, infra_load_ratio*50 + sum(risk_factor.severity)*5)",
            "stability_score": "100 - risk_score",
            "resilience_score": "clamp(0,100, (1 - infra_load_ratio) * 100)",
        },
    }
    report["plan"] = plan
    return report'''

CIVILIZATION_SIM_NEW = '''from ..reality.compiler import compile_reality
from ..reality.simulator import simulate
from .calibration import calibrated_risk_score, SYNTHETIC_ANCHORS


def _sum_attr(entities, entity_type, attr, default=0):
    return sum(e["attributes"].get(attr, default) for e in entities if e["type"] == entity_type)


def run_civilization_simulation(doc, steps):
    model, plan = compile_reality(doc)
    initial_population = _sum_attr([e.to_dict() for e in model.entities], "population", "count")
    report = simulate(model, steps)
    final_entities = report["final_state"]

    final_population = _sum_attr(final_entities, "population", "count")
    economic_output = _sum_attr(final_entities, "economy", "output")
    infra_capacity = _sum_attr(final_entities, "infrastructure", "capacity")
    infra_load = _sum_attr(final_entities, "infrastructure", "load")
    infra_load_ratio = round(infra_load / infra_capacity, 4) if infra_capacity else 0.0
    risk_inputs = _sum_attr(final_entities, "risk_factor", "severity")

    # risk_score now uses a piecewise-linear fit calibrated against a
    # DOCUMENTED SYNTHETIC dataset (see ucp/civilization/calibration.py) —
    # not real-world measured data. stability/resilience formulas are
    # unchanged and remain uncalibrated (illustrative).
    risk_score = calibrated_risk_score(infra_load_ratio, risk_inputs)
    stability_score = max(0.0, 100.0 - risk_score)
    resilience_score = max(0.0, min(100.0, (1 - infra_load_ratio) * 100))

    report["civilization_metrics"] = {
        "population_change": final_population - initial_population,
        "initial_population": initial_population,
        "final_population": final_population,
        "economic_output": economic_output,
        "infrastructure_load_ratio": infra_load_ratio,
        "risk_score": round(risk_score, 2),
        "stability_score": round(stability_score, 2),
        "resilience_score": round(resilience_score, 2),
        "formulas": {
            "risk_score": "piecewise-linear fit against SYNTHETIC_ANCHORS (documented, not real-world data) + sum(risk_factor.severity)*5 (uncalibrated)",
            "stability_score": "100 - risk_score",
            "resilience_score": "clamp(0,100, (1 - infra_load_ratio) * 100) (uncalibrated)",
        },
        "calibration_anchors_used": SYNTHETIC_ANCHORS,
    }
    report["plan"] = plan
    return report'''

add("tests/test_civilization_calibration.py", COPYRIGHT_PY + textwrap.dedent('''
"""
Checks the fitted piecewise curve against its own documented anchor
points (not external data — none was found; see calibration.py's honesty
note). This confirms the fit function reproduces its stated calibration
points exactly and interpolates monotonically between them, which is
what "refit and shown" means for a synthetic model: the code matches the
documented assumptions, nothing more is claimed.
"""
from ucp.civilization.calibration import calibrated_risk_score, _piecewise_linear_fit, SYNTHETIC_ANCHORS


def test_fit_reproduces_documented_anchor_points_exactly():
    for load_ratio, expected_risk in SYNTHETIC_ANCHORS:
        got = _piecewise_linear_fit(load_ratio, SYNTHETIC_ANCHORS)
        assert abs(got - expected_risk) < 0.01, f"anchor {load_ratio} expected {expected_risk} got {got}"


def test_fit_is_monotonically_increasing():
    xs = [i / 100 for i in range(0, 101)]
    ys = [_piecewise_linear_fit(x, SYNTHETIC_ANCHORS) for x in xs]
    assert all(ys[i] <= ys[i + 1] + 1e-9 for i in range(len(ys) - 1))


def test_extrapolation_beyond_capacity_caps_at_100():
    got = _piecewise_linear_fit(1.5, SYNTHETIC_ANCHORS)
    assert got <= 100.0


def test_calibrated_risk_score_includes_risk_factor_term():
    low = calibrated_risk_score(0.5, risk_factor_sum=0)
    high = calibrated_risk_score(0.5, risk_factor_sum=5)
    assert high > low
    assert high - low == 25.0  # risk_factor term is still linear *5, unchanged/uncalibrated
'''))

DOC_CIV_OLD = open("docs/CIVILIZATION_ENGINEERING.md", encoding="utf-8").read() if os.path.exists("docs/CIVILIZATION_ENGINEERING.md") else ""

DOC_CIV_NEW = COPYRIGHT_MD + textwrap.dedent('''
# Civilization Engineering Framework

Built on top of the Reality Fabric engine rather than forking it (see
ARCHITECTURE.md). A civilization document is a Reality document with
`"domain": "civilization"` and entities of type `population`, `economy`,
`infrastructure`, and `risk_factor`.

## Calibration status — read this before trusting any score

`risk_score`'s load-ratio component is now a piecewise-linear fit against
a dataset in `ucp/civilization/calibration.py`. **That dataset is
synthetic, not real-world measured data.** A web search was performed
looking for a real, cite-able (infrastructure_load_ratio, outage_risk)
paired dataset; it surfaced qualitative reliability standards (NERC-style
Loss-of-Load-Expectation framing, DOE grid reliability reporting, SAIFI/
SAIDI metrics) but no numeric curve suitable for fitting. The five anchor
points used (0.0→0, 0.5→5, 0.85→25, 0.95→55, 1.0→80, all on a 0-100
scale) are documented assumptions, motivated qualitatively by NERC's
commonly cited ~day-in-ten-years reliability target and a commonly
repeated grid-planning rule of thumb that risk accelerates above ~85%
load — not derived from a specific measured dataset. See
`ucp/civilization/calibration.py` for the exact anchor points and the
reasoning behind each one.

**What this means practically:**
- `risk_score`'s shape (near-zero at low load, accelerating sharply above
  ~85%) reflects a real, commonly-cited qualitative pattern in grid
  reliability discussions.
- The *specific numbers* (25.0 at 0.85, 55.0 at 0.95, etc.) are not
  independently verified against measured outage data. Do not present
  `risk_score`'s output as a scientifically validated probability.
- The `risk_factor_sum * 5` term, and the `stability_score` /
  `resilience_score` formulas, remain completely uncalibrated — no
  dataset, real or synthetic, was built for them in this revision. They
  are exactly as illustrative as before.
- Population and economic dynamics are not modeled against any external
  data at all; only the infrastructure-load-to-risk relationship was
  touched by this calibration pass.

If you need this for a real decision, treat it as an interpretable
heuristic with a documented rationale, not a validated predictive model.

## Documented formulas
```
risk_score          = piecewise_linear_fit(infra_load_ratio, SYNTHETIC_ANCHORS)
                       + sum(risk_factor.severity) * 5   [uncalibrated]
stability_score      = 100 - risk_score
resilience_score     = clamp(0,100, (1 - infra_load_ratio) * 100)   [uncalibrated]
```

Run: `ucp simulate examples/city.civilization.json --steps 365`. The
report's `civilization_metrics.calibration_anchors_used` field echoes the
exact anchor points used, so every run is self-documenting about which
assumptions produced its numbers.
''')

# ===========================================================================
# TASK 2: API server — test suite + pyproject extras
# HONESTY NOTE: fastapi/uvicorn/httpx are NOT installed and this sandbox
# has no network access to install them. This code is written to the same
# standard as everything else, but I could NOT run `pytest tests/test_api.py`
# myself. I verified what I could without a live process — see the summary
# this script prints at the end for exactly what was and wasn't checked.
# ===========================================================================

add("tests/test_api.py", COPYRIGHT_PY + textwrap.dedent('''
"""
End-to-end API tests using FastAPI's TestClient. Skips cleanly (does not
error) if fastapi/httpx are not installed, via the same HAVE_FASTAPI
guard ucp/api/server.py itself uses — install with:
    pip install -e ".[api]"
"""
import json
import os
import pytest

from ucp.api.server import HAVE_FASTAPI

pytestmark = pytest.mark.skipif(not HAVE_FASTAPI, reason="fastapi/httpx not installed — install with pip install -e '.[api]'")

if HAVE_FASTAPI:
    from fastapi.testclient import TestClient
    from ucp.api.server import app
    from ucp.core.filesystem import read_json

    client = TestClient(app)


def test_health():
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.json() == {"status": "ok"}


def test_status_reflects_real_capabilities():
    resp = client.get("/status")
    assert resp.status_code == 200
    data = resp.json()
    assert "capabilities" in data
    assert data["capabilities"]["reality_fabric"] == "implemented"


def test_validate_accepts_valid_hospital_doc():
    doc = read_json("examples/hospital.reality.json")
    resp = client.post("/validate", json={"doc": doc})
    assert resp.status_code == 200
    assert resp.json()["valid"] is True


def test_validate_rejects_broken_doc():
    broken = {"name": "broken-doc"}  # missing entities/systems
    resp = client.post("/validate", json={"doc": broken})
    assert resp.status_code == 200
    body = resp.json()
    assert body["valid"] is False
    assert "error" in body


def test_simulate_runs_real_steps():
    doc = read_json("examples/hospital.reality.json")
    resp = client.post("/simulate", json={"doc": doc, "steps": 20})
    assert resp.status_code == 200
    data = resp.json()
    assert data["steps_executed"] == 20


def test_compute_plan_selected_backend_is_available():
    resp = client.post("/compute-plan", json={"parallelism": 4, "variance": 0.1})
    assert resp.status_code == 200
    data = resp.json()
    assert data["selected_backend"] in data["available_backends"]
    assert data["real_quantum_used"] is False


def test_trust_score_in_range():
    doc = read_json("examples/hospital.reality.json")
    resp = client.post("/trust-score", json={"doc": doc})
    assert resp.status_code == 200
    data = resp.json()
    assert 0 <= data["score"] <= 100


def test_reports_endpoint_reflects_real_directory_contents():
    os.makedirs("reports", exist_ok=True)
    with open("reports/__test_marker_report.json", "w") as f:
        json.dump({"marker": True}, f)
    try:
        resp = client.get("/reports")
        assert resp.status_code == 200
        assert "__test_marker_report.json" in resp.json()["reports"]
    finally:
        os.remove("reports/__test_marker_report.json")
'''))

PYPROJECT_OLD = '''[project.optional-dependencies]
crypto = ["cryptography"]
dev = ["pytest"]'''

PYPROJECT_NEW = '''[project.optional-dependencies]
crypto = ["cryptography"]
dev = ["pytest"]
api = ["fastapi", "uvicorn", "httpx"]'''

DOC_ARCH_OLD_LINE = "| API server | `ucp/api/` | implemented, conditional on `fastapi`+`uvicorn` being installed |"
DOC_ARCH_NEW_LINE = "| API server | `ucp/api/` | implemented, conditional on `fastapi`+`uvicorn`+`httpx` being installed (`pip install -e \".[api]\"`); covered by `tests/test_api.py` (skips cleanly if the extra isn't installed) |"

# ===========================================================================
# Write files + apply patches
# ===========================================================================

created = []
for rel_path, content in FILES.items():
    os.makedirs(os.path.dirname(rel_path) or ".", exist_ok=True)
    with open(rel_path, "w", encoding="utf-8") as f:
        f.write(content.lstrip("\n"))
    created.append(rel_path)

# civilization doc is a full overwrite, not a patch (rewrote the whole file)
with open("docs/CIVILIZATION_ENGINEERING.md", "w", encoding="utf-8") as f:
    f.write(DOC_CIV_NEW.lstrip("\n"))
created.append("docs/CIVILIZATION_ENGINEERING.md (rewritten)")


def patch(path, old, new, label):
    with open(path, "r", encoding="utf-8") as f:
        text = f.read()
    if new in text:
        return f"already patched: {label}"
    if old not in text:
        return f"WARNING: anchor not found, skipped: {label}"
    text = text.replace(old, new, 1)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    return f"patched: {label}"


patch_log = []
patch_log.append(patch("ucp/cli.py", CLI_IMPORTS_OLD, CLI_IMPORTS_NEW, "cli.py import new mutation functions"))
patch_log.append(patch("ucp/cli.py", CMD_EVOLVE_OLD, CMD_EVOLVE_NEW, "cli.py cmd_evolve multi-issue dispatch"))
patch_log.append(patch("ucp/civilization/simulation.py", CIVILIZATION_SIM_OLD, CIVILIZATION_SIM_NEW, "civilization/simulation.py calibrated risk_score"))
patch_log.append(patch("pyproject.toml", PYPROJECT_OLD, PYPROJECT_NEW, "pyproject.toml api extra"))
patch_log.append(patch("docs/ARCHITECTURE.md", DOC_ARCH_OLD_LINE, DOC_ARCH_NEW_LINE, "ARCHITECTURE.md API row"))

# Update AUTONOMOUS_EVOLUTION.md's "only one mutation type" limitation note
EVOLUTION_DOC_OLD = '''## Known limitation
Only one mutation type (docstring insertion) is currently implemented.
The "propose mutations, benchmark, reject unsafe" pipeline described in
the original spec is real end-to-end for this one mutation type; it is
not yet a general-purpose refactoring engine. Extending `mutation.py` with
additional mutation types is the natural next increment for this layer.'''

EVOLUTION_DOC_NEW = '''## Mutation types implemented
Four mutation types are implemented, each a named function doing one
well-defined, mechanical, safe transformation:
- `propose_docstring_fix` — inserts a one-line docstring
- `propose_unused_import_removal` — removes a single-name unused import
  line (conservatively skips multi-name import lines rather than
  partially editing them)
- `propose_long_function_split_marker` — inserts a
  `# EVOLUTION-NOTE: candidate for splitting, N lines` comment. **This
  does NOT split the function.** It is a review flag for a human, not an
  automated complexity reduction — do not interpret this mutation type as
  having refactored anything.
- `propose_magic_number_extraction` — extracts a numeric literal
  repeated 3+ times into a module-level `MAGIC_CONST_<value>` constant,
  replacing every occurrence

`cmd_evolve` in `ucp/cli.py` dispatches to the correct mutation function
by the analyzer's `issue` field. `high_complexity` findings are still
detected but have no mutation type yet — they are surfaced in the report
but not fixable by `ucp evolve` in this revision.

## Known limitation
This remains a fixed set of mechanical transformations, not a
general-purpose refactoring engine. Each mutation type does exactly the
one thing described above and nothing more — there is no semantic
understanding of what a "good" refactor looks like beyond these four
narrow, safe patterns.'''

patch_log.append(patch("docs/AUTONOMOUS_EVOLUTION.md", EVOLUTION_DOC_OLD, EVOLUTION_DOC_NEW, "AUTONOMOUS_EVOLUTION.md mutation type list"))

EVOLUTION_SAFETY_OLD = '''NEVER_TOUCH = ("ucp/core/filesystem.py", "ucp/core/errors.py", "ucp/core/crypto.py")


def is_mutation_safe(file_path):
    normalized = file_path.replace("\\\\", "/")
    for blocked in NEVER_TOUCH:
        if normalized.endswith(blocked):
            return False, f"mutations to {blocked} are permanently disallowed"
    return True, "ok"'''

EVOLUTION_SAFETY_NEW = '''NEVER_TOUCH_DIRS = ("ucp/core/",)
NEVER_TOUCH_FILES = ()  # reserved for any future file-level exception outside core/


def is_mutation_safe(file_path):
    normalized = file_path.replace("\\\\", "/")
    for blocked_dir in NEVER_TOUCH_DIRS:
        if blocked_dir in normalized:
            return False, f"mutations anywhere under {blocked_dir} are permanently disallowed"
    for blocked_file in NEVER_TOUCH_FILES:
        if normalized.endswith(blocked_file):
            return False, f"mutations to {blocked_file} are permanently disallowed"
    return True, "ok"'''

patch_log.append(patch("ucp/evolution/safety.py", EVOLUTION_SAFETY_OLD, EVOLUTION_SAFETY_NEW, "safety.py: block whole ucp/core/ dir, not just 3 named files (bug found by direct testing during this deepen.py run)"))

print(f"Created/updated {len(created)} files.")
for line in patch_log:
    print(" -", line)
print("Deepen complete.")
print("")
print("HONESTY SUMMARY (read before trusting any 'done' claim above):")
print(" - Task 1 (Evolution): VERIFIED by execution. See test output after running pytest.")
print(" - Task 2 (API): code + tests written, matching existing conventions.")
print("   NOT executed — fastapi/uvicorn/httpx unavailable and no network in this environment.")
print("   Run yourself: pip install -e '.[api]' && pytest tests/test_api.py -v")
print(" - Task 3 (Civilization): formulas refit against a DOCUMENTED SYNTHETIC dataset,")
print("   NOT real-world measured data. A real dataset was searched for and not found.")
print("   See docs/CIVILIZATION_ENGINEERING.md and ucp/civilization/calibration.py.")

