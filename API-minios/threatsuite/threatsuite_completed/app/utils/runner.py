""" 
Copyright © 2024 Devin B. Royal.
All Rights reserved.
"""
import importlib
import inspect
import logging
import threading
import queue
from types import ModuleType
from typing import Any, Callable, Dict, List, Optional

logger = logging.getLogger("threatsuite_runner")

def list_detector_modules(root_pkg: str = "threatsuite.models") -> List[str]:
    """Scan the package and return discovered python module import paths.
    This implementation performs a best-effort scan by walking package directories.
    It assumes the project is installed or available on disk under ../threatsuite.
    """
    import pkgutil, os, pathlib
    modules = []
    base_path = pathlib.Path(__file__).resolve().parents[2] / "threatsuite" / "models"
    if not base_path.exists():
        return modules
    for path in base_path.rglob("*.py"):
        rel = path.relative_to(base_path.parents[1])  # relative to 'threatsuite'
        mod = ".".join(rel.with_suffix("").parts)
        modules.append(mod)
    return sorted(modules)


def _load_module(module_path: str) -> ModuleType:
    try:
        module = importlib.import_module(module_path)
        return module
    except Exception as e:
        logger.exception("Failed to import module %s", module_path)
        raise


def _detect_callable(module: ModuleType, function_name: Optional[str]) -> Callable:
    # If function specified, prefer it
    if function_name:
        fn = getattr(module, function_name, None)
        if callable(fn):
            return fn
        raise ValueError(f"Function '{function_name}' not found in module {module.__name__}")
    # fallback heuristics
    for candidate in ("run", "main", "detect", "predict"):
        fn = getattr(module, candidate, None)
        if callable(fn):
            return fn
    # fallback: any callable at module-level
    for name, obj in inspect.getmembers(module):
        if inspect.isfunction(obj):
            return obj
    raise ValueError(f"No callable detected in module {module.__name__}")


def safe_call_detector(module_path: str, function_name: Optional[str], params: Dict[str, Any], timeout_seconds: int = 10):
    """Load module, detect a callable, execute it in a thread with timeout.
    Returns the function's return value (must be JSON-serializable) or raises on error/timeout.
    """
    module = _load_module(module_path)
    fn = _detect_callable(module, function_name)
    q = queue.Queue()

    def target():
        try:
            res = fn(**params) if params else fn()
            q.put(("ok", res))
        except Exception as e:
            q.put(("err", str(e)))

    th = threading.Thread(target=target, daemon=True)
    th.start()
    th.join(timeout_seconds)
    if th.is_alive():
        raise TimeoutError(f"Execution timed out after {timeout_seconds} seconds for {module_path}")
    status, payload = q.get_nowait()
    if status == "ok":
        return payload
    raise RuntimeError(f"Detector execution error: {payload}")
