# Copyright (c) 2026 Devin B. Royal. All rights reserved.
# Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited.
# Proprietary and confidential.

import json
import math
import statistics
import sys
from typing import Any, Dict, List

def score(payload: Dict[str, Any]) -> Dict[str, Any]:
    values = [float(x) for x in payload.get("values", [])]
    if len(values) < 3:
        raise ValueError("values must contain at least 3 numeric observations")
    target = float(payload.get("target", values[-1]))
    mean = statistics.fmean(values)
    stdev = statistics.pstdev(values) or 1.0
    median = statistics.median(values)
    mad = statistics.median([abs(x - median) for x in values]) or 1.0
    z = abs(target - mean) / stdev
    robust = abs(target - median) / (1.4826 * mad)
    drift = abs(values[-1] - values[0]) / (abs(values[0]) + 1.0)
    score_value = min(100.0, (0.55 * z + 0.35 * robust + 0.10 * drift) * 18.0)
    reasons = []
    if z > 2.5:
        reasons.append("standard_deviation_breakout")
    if robust > 3:
        reasons.append("median_absolute_deviation_breakout")
    if drift > 0.35:
        reasons.append("series_drift")
    if not reasons:
        reasons.append("within_expected_behavior")
    return {
        "algorithm": "AegisAdaptiveAnomaly",
        "target": target,
        "score": round(score_value, 4),
        "severity": "critical" if score_value >= 80 else "high" if score_value >= 60 else "medium" if score_value >= 35 else "low",
        "explanation": reasons,
        "baseline": {"mean": round(mean, 6), "stdev": round(stdev, 6), "median": round(median, 6), "mad": round(mad, 6)}
    }

def main() -> None:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
        print(json.dumps(score(payload), indent=2, sort_keys=True))
    except Exception as exc:
        print(json.dumps({"error": str(exc)}, indent=2), file=sys.stderr)
        sys.exit(2)

if __name__ == "__main__":
    main()

# End of file. © 2026 Devin B. Royal. All rights reserved.
