<!-- Copyright (c) 2026, Devin B. Royal. All rights reserved. -->

# Autonomous Software Evolution Framework

- **Analyzer** (`ucp/evolution/analyzer.py`): real static analysis using
  Python's stdlib `ast` module. Flags functions over 50 lines, functions
  missing a docstring, and a hand-rolled cyclomatic-complexity
  approximation (branch-node count + 1). No external dependency.
- **Mutation** (`ucp/evolution/mutation.py`): currently implements one
  concrete, mechanical, safe transformation — inserting a one-line
  docstring into a flagged function — computed with `ast` + `difflib` and
  expressed as a real unified diff, not a description of one.
- **Safety** (`ucp/evolution/safety.py`): a hard-coded, non-overridable
  blocklist (`ucp/core/filesystem.py`, `ucp/core/errors.py`,
  `ucp/core/crypto.py`) rejects mutations to those files even with
  `--apply`.
- **Benchmark** (`ucp/evolution/benchmark.py`): real before/after wall-clock
  timing using the Reality simulator as the workload.
- **Default is dry-run.** `--apply` is required to write anything, and
  even then only outside the blocklist.

Run: `ucp evolve ucp/reality` (dry-run) or `ucp evolve <path> --apply`.

## Mutation types implemented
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
narrow, safe patterns.
