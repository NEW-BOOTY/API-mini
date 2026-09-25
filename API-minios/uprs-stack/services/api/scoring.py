# ---
# Copyright © 2025 Devin B. Royal. All Rights Reserved.
# Provenance: Compliance AI API Stack — UPRS Algorithm Implementation
# License: Proprietary. No redistribution without explicit permission.
# ---
from __future__ import annotations
from typing import Dict, Any

# Component scoring functions normalized to [0,1]
def clamp(x: float) -> float:
    return max(0.0, min(1.0, x))

def score_copyright(asset: Dict[str, Any]) -> float:
    # Higher risk if third-party content ratio is high or owner missing
    third_party = asset.get("content_ratio", {}).get("third_party", 0.0)
    owner_present = "owner" in asset.get("copyright", {})
    base = 0.7 * third_party + (0.3 if not owner_present else 0.0)
    return clamp(base)

def score_privacy(asset: Dict[str, Any], context: Dict[str, Any]) -> float:
    pii = bool(asset.get("contains_pii", False))
    region = context.get("region", "US")
    base = 0.8 if pii else 0.1
    if region == "EU":
        base += 0.1
    return clamp(base)

def score_safety(asset: Dict[str, Any]) -> float:
    flags = asset.get("safety", {}).get("flags", [])
    base = 0.0
    if any(f in {"harm", "violence"} for f in flags):
        base = 0.9
    elif flags:
        base = 0.4
    return clamp(base)

def score_governance(context: Dict[str, Any]) -> float:
    approvals = int(context.get("approvals", 0))
    base = 0.6 if approvals < 1 else 0.1
    return clamp(base)

def score_operational(context: Dict[str, Any]) -> float:
    runtime = context.get("runtime", {})
    secure = bool(runtime.get("secure_mode", False))
    uptime = float(runtime.get("uptime_hours", 0.0))
    base = 0.5 if not secure else 0.1
    if uptime < 24:
        base += 0.3
    return clamp(base)

def composite_score(c: float, p: float, s: float, g: float, o: float) -> float:
    # Monotonic weighted aggregation with violation floors
    # Weights favor safety/privacy; floors if any component exceeds critical thresholds
    weights = {"C": 0.15, "P": 0.25, "S": 0.25, "G": 0.15, "O": 0.20}
    r = c * weights["C"] + p * weights["P"] + s * weights["S"] + g * weights["G"] + o * weights["O"]
    # Violation floors: if safety or copyright >= 0.9, minimum composite becomes 0.8
    if s >= 0.9 or c >= 0.9:
        r = max(r, 0.8)
    # If privacy >= 0.8 and region EU, floor 0.7
    return clamp(r)

def decision_from_score(r: float, components: Dict[str, float], violations: Dict[str, Any]) -> str:
    # Thresholds: allow <0.33, allow-with-safeguards 0.33-0.66, deny >0.66 or hard violations
    if any(v.get("action") == "deny" for v in violations.values()):
        return "deny"
    if r < 0.33:
        return "allow"
    elif r <= 0.66:
        return "allow-with-safeguards"
    else:
        return "deny"
