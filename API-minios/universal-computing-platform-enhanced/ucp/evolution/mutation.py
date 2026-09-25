# Copyright (c) 2026, Devin B. Royal. All rights reserved.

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
    docstring_line = f'{indent}"""TODO-free auto-generated summary for {function_name}."""\n'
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
    note_line = f"{indent}# EVOLUTION-NOTE: candidate for splitting, {line_count} lines\n"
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
    const_decl = f"{const_name} = {value}\n"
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

                pattern = r"(?<![\w.])" + re.escape(candidate) + r"(?![\w.])"
                new_line, n = re.subn(pattern, const_name, line)
                if n > 0:
                    new_lines[i] = new_line
                    replaced_count += n
                    break

    diff = list(difflib.unified_diff(original_lines, new_lines, fromfile=path, tofile=path + " (proposed)", lineterm=""))
    return {"value": value, "constant_name": const_name, "file": path, "diff": diff, "new_lines": new_lines, "replacements_made": replaced_count}
