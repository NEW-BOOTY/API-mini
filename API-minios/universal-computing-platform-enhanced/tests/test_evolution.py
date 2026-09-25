# Copyright (c) 2026, Devin B. Royal. All rights reserved.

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
    src = "import os\nimport sys\n\n\ndef f():\n    return sys.path\n"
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
    body_lines = "\n".join(f"    x{i} = {i}" for i in range(60))
    src = f"def long_func():\n    \"\"\"doc.\"\"\"\n{body_lines}\n    return x0\n"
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
    src = "def area(r):\n    return 3.14159 * r * r\n\n\ndef circumference(r):\n    return 2 * 3.14159 * r\n\n\ndef double_area(r):\n    return 2 * area(r) * 3.14159 / 3.14159\n"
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
