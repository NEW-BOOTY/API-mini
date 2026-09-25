#!/usr/bin/env python3
"""
Chimera Polyglot Orchestrator – Enhanced Edition
Copyright (c) 2026 Devin (paidmecash). All rights reserved.

Features:
- Polyglot agent deployment (Python, JavaScript, Java, C)
- Break & rebuild phases with configurable levels
- Parallel agent execution (optional)
- Structured logging (file + console)
- Dry-run mode
- Error recovery and detailed logging
- Scenario variable interpolation (env vars)
- Command-line flags (--dry-run, --log-dir, --timeout)
- Validates agent commands before execution
"""

import argparse
import logging
import os
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
from typing import Any, Dict, List, Optional

import yaml

# ----------------------------------------------------------------------
# Logging setup
# ----------------------------------------------------------------------
def setup_logging(log_dir: Optional[Path] = None, verbose: bool = False):
    """Configure logging to console and optionally to a file."""
    level = logging.DEBUG if verbose else logging.INFO
    fmt = "%(asctime)s [%(levelname)s] %(name)s: %(message)s"
    handlers = [logging.StreamHandler(sys.stdout)]
    if log_dir:
        log_dir.mkdir(parents=True, exist_ok=True)
        handlers.append(logging.FileHandler(log_dir / "chimera.log", encoding="utf-8"))
    logging.basicConfig(level=level, format=fmt, handlers=handlers)
    return logging.getLogger("chimera")

# ----------------------------------------------------------------------
# Helper: substitute environment variables in strings
# ----------------------------------------------------------------------
def interpolate(value: Any) -> Any:
    """Recursively replace $VAR or ${VAR} with environment variables."""
    if isinstance(value, str):
        return os.path.expandvars(value)
    elif isinstance(value, dict):
        return {k: interpolate(v) for k, v in value.items()}
    elif isinstance(value, list):
        return [interpolate(elem) for elem in value]
    return value

# ----------------------------------------------------------------------
# Core orchestrator
# ----------------------------------------------------------------------
class PolyglotOrchestrator:
    """Reads a YAML scenario and executes phases sequentially or in parallel."""

    # ------------------------------------------------------------------
    def __init__(self, scenario_file: str, dry_run: bool = False, parallel: bool = False,
                 timeout: int = 30, log_dir: Optional[Path] = None):
        self.scenario_file = scenario_file
        self.dry_run = dry_run
        self.parallel = parallel
        self.timeout = timeout          # per-agent timeout (seconds)
        self.log_dir = log_dir
        self.logger = logging.getLogger("chimera")

        with open(scenario_file, "r", encoding="utf-8") as f:
            raw = yaml.safe_load(f)
        # Substitute env vars in the whole scenario
        self.scenario = interpolate(raw)
        self.phases = self.scenario.get("phases", [])
        self.agents = []                # keep track for later?

        self.logger.info("Loaded scenario: %s", self.scenario.get("name", "unnamed"))
        if self.dry_run:
            self.logger.warning("DRY-RUN MODE – no commands will be executed")

    # ------------------------------------------------------------------
    def run(self) -> None:
        """Execute all phases."""
        # Pre‑validate scenario
        self._validate()

        # If parallel, collect all agents first and run them concurrently
        if self.parallel:
            self._run_parallel()
            return

        # Sequential execution (original behaviour)
        for idx, phase in enumerate(self.phases, start=1):
            self.logger.info("Phase %d/%d", idx, len(self.phases))
            try:
                if "agent" in phase:
                    self._deploy_agent(phase["agent"])
                elif "break" in phase:
                    self._apply_break(phase["break"])
                elif "rebuild" in phase:
                    self._do_rebuild()
                else:
                    self.logger.warning("Unknown phase: %s", phase)
            except Exception as exc:
                self.logger.error("Phase failed: %s", exc)
                # Continue with next phase? (decide – for now we continue)
                continue

        self.logger.info("Scenario completed.")

    # ------------------------------------------------------------------
    def _validate(self) -> None:
        """Basic scenario validation."""
        if not isinstance(self.phases, list):
            raise ValueError("'phases' must be a list")
        for phase in self.phases:
            if not isinstance(phase, dict):
                raise ValueError(f"Each phase must be a dict, got {type(phase)}")
            keys = list(phase.keys())
            if len(keys) != 1:
                raise ValueError(f"Phase must have exactly one key (agent/break/rebuild), got {keys}")
            key = keys[0]
            if key not in ("agent", "break", "rebuild"):
                raise ValueError(f"Unknown phase key: {key}")

    # ------------------------------------------------------------------
    # Agent deployment
    # ------------------------------------------------------------------
    def _deploy_agent(self, agent_cfg: Dict[str, Any]) -> None:
        lang = agent_cfg.get("language", "python").lower()
        agent_type = agent_cfg.get("type", "web")          # NEW: explicit agent type
        target = agent_cfg.get("target", "")
        actions = agent_cfg.get("actions", [])
        # Optional: extra environment or flags
        env = agent_cfg.get("env", {})
        cwd = agent_cfg.get("cwd", None)

        # Build command based on language
        cmd = self._build_agent_command(lang, agent_type, target, actions)

        if self.dry_run:
            self.logger.info("[DRY-RUN] Would run: %s (env=%s, cwd=%s)", " ".join(cmd), env, cwd)
            return

        self.logger.info("Deploying %s agent (%s) → %s", lang, agent_type, " ".join(cmd))
        try:
            result = subprocess.run(
                cmd,
                env={**os.environ, **env} if env else None,
                cwd=cwd,
                capture_output=True,
                text=True,
                timeout=self.timeout,
                check=False
            )
            self._log_subprocess_result(result)
        except subprocess.TimeoutExpired:
            self.logger.error("Agent timed out after %d seconds", self.timeout)
        except Exception as exc:
            self.logger.error("Failed to run agent: %s", exc)

    # ------------------------------------------------------------------
    def _build_agent_command(self, lang: str, agent_type: str, target: str, actions: List[str]) -> List[str]:
        """Construct the command line for a given language and agent type."""
        if lang == "python":
            return [sys.executable, "src/py/mimics/generic_mimic.py", agent_type, target] + actions
        elif lang == "javascript":
            return ["node", "src/js/mimics/generic_mimic.js", target] + actions
        elif lang == "c":
            # Our C binary is bin/break_tool; mimic mode is invoked with "mimic" argument
            binary = "./bin/break_tool"
            return [binary, "mimic", target] + actions
        elif lang == "java":
            return ["java", "-cp", "bin/java-mimics.jar", "MimicLauncher", agent_type, target] + actions
        else:
            raise ValueError(f"Unsupported language: {lang}")

    # ------------------------------------------------------------------
    # Break phase
    # ------------------------------------------------------------------
    def _apply_break(self, break_cfg: Dict[str, Any]) -> None:
        level = break_cfg.get("level", 1)
        modules = break_cfg.get("modules", [])
        cmd = ["./bin/break_tool", "break", str(level)] + modules

        if self.dry_run:
            self.logger.info("[DRY-RUN] Would run: %s", " ".join(cmd))
            return

        self.logger.info("Applying break (level=%d): %s", level, " ".join(cmd))
        try:
            result = subprocess.run(cmd, capture_output=True, text=True, timeout=self.timeout, check=False)
            self._log_subprocess_result(result)
        except subprocess.TimeoutExpired:
            self.logger.error("Break phase timed out")
        except Exception as exc:
            self.logger.error("Break failed: %s", exc)

    # ------------------------------------------------------------------
    # Rebuild phase
    # ------------------------------------------------------------------
    def _do_rebuild(self) -> None:
        # By default there is no rebuild_tool – we simulate or call the break_tool with "rebuild"?
        rebuild_binary = "./bin/rebuild_tool"
        if not Path(rebuild_binary).exists():
            self.logger.warning("Rebuild tool not found: %s. Skipping rebuild.", rebuild_binary)
            return
        if self.dry_run:
            self.logger.info("[DRY-RUN] Would run: %s", rebuild_binary)
            return
        self.logger.info("Starting rebuild…")
        try:
            result = subprocess.run([rebuild_binary], capture_output=True, text=True, timeout=self.timeout, check=False)
            self._log_subprocess_result(result)
        except Exception as exc:
            self.logger.error("Rebuild failed: %s", exc)

    # ------------------------------------------------------------------
    # Parallel execution
    # ------------------------------------------------------------------
    def _run_parallel(self) -> None:
        """Run all agent phases concurrently, then break/rebuild in order."""
        agent_phases = [p for p in self.phases if "agent" in p]
        other_phases = [p for p in self.phases if "agent" not in p]

        if agent_phases:
            self.logger.info("Launching %d agents in parallel…", len(agent_phases))
            with ThreadPoolExecutor(max_workers=len(agent_phases)) as executor:
                futures = {executor.submit(self._deploy_agent, p["agent"]): p for p in agent_phases}
                for future in as_completed(futures):
                    phase = futures[future]
                    try:
                        future.result()
                    except Exception as exc:
                        self.logger.error("Parallel agent failed: %s", exc)

        # Run non‑agent phases sequentially
        for phase in other_phases:
            if "break" in phase:
                self._apply_break(phase["break"])
            elif "rebuild" in phase:
                self._do_rebuild()

    # ------------------------------------------------------------------
    # Log subprocess output
    # ------------------------------------------------------------------
    def _log_subprocess_result(self, result: subprocess.CompletedProcess) -> None:
        if result.stdout:
            self.logger.info("stdout:\n%s", result.stdout.strip())
        if result.stderr:
            self.logger.warning("stderr:\n%s", result.stderr.strip())
        if result.returncode != 0:
            self.logger.error("Command exited with code %d", result.returncode)

# ----------------------------------------------------------------------
# CLI entry point
# ----------------------------------------------------------------------
def main():
    parser = argparse.ArgumentParser(
        description="Chimera Polyglot Orchestrator – run polyglot red-team scenarios"
    )
    parser.add_argument("scenario", help="Path to YAML scenario file")
    parser.add_argument("--dry-run", action="store_true", help="Print commands without executing")
    parser.add_argument("--parallel", action="store_true", help="Run agent phases concurrently")
    parser.add_argument("--timeout", type=int, default=30, help="Timeout per command (seconds)")
    parser.add_argument("--log-dir", type=Path, default=Path("logs"), help="Directory for log files")
    parser.add_argument("--verbose", action="store_true", help="Enable debug logging")
    args = parser.parse_args()

    log = setup_logging(args.log_dir, args.verbose)

    orchestrator = PolyglotOrchestrator(
        scenario_file=args.scenario,
        dry_run=args.dry_run,
        parallel=args.parallel,
        timeout=args.timeout,
        log_dir=args.log_dir
    )
    orchestrator.run()

if __name__ == "__main__":
    main()