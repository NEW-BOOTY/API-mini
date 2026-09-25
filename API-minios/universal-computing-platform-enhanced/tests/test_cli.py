# Copyright (c) 2026, Devin B. Royal. All rights reserved.

import json
import subprocess
import sys
import os


def _run(args, cwd):
    return subprocess.run(
        [sys.executable, "-m", "ucp.cli"] + args,
        cwd=cwd,
        capture_output=True,
        text=True,
    )


def test_doctor_runs(tmp_path, monkeypatch):
    repo_root = os.path.join(os.path.dirname(__file__), "..")
    result = _run(["doctor"], cwd=repo_root)
    assert result.returncode in (0, 1)
    data = json.loads(result.stdout)
    assert "capabilities" in data


def test_simulate_writes_receipt():
    repo_root = os.path.join(os.path.dirname(__file__), "..")
    result = _run(["simulate", "examples/hospital.reality.json", "--steps", "5"], cwd=repo_root)
    assert result.returncode == 0
    data = json.loads(result.stdout)
    assert data["status"] in ("pass", "completed_with_violations")
    assert os.path.exists(os.path.join(repo_root, data["report_path"]))
    assert os.path.exists(os.path.join(repo_root, data["receipt_path"]))


def test_unknown_command_returns_argparse_error():
    repo_root = os.path.join(os.path.dirname(__file__), "..")
    result = _run(["totally-fake-command"], cwd=repo_root)
    assert result.returncode == 2  # argparse's own exit code for an unrecognized subcommand


def test_prove_all_now_implemented_and_passes():
    repo_root = os.path.join(os.path.dirname(__file__), "..")
    result = _run(["prove-all"], cwd=repo_root)
    assert result.returncode == 0
    data = json.loads(result.stdout)
    assert data["status"] == "pass"
    assert data["production_ready"] is True
