# models/meta/meta_learner.py
#!/usr/bin/env python3
import sys, json, time

def combine(scores):
    # scores dict: {"phish": float, "impersonation": float, "uba": float, "deepfake": float, "provenance": float}
    w = {"phish":0.25, "impersonation":0.2, "uba":0.25, "deepfake":0.2, "provenance":0.1}
    raw = sum(w[k]*scores.get(k, 0.0) for k in w)
    # Isotonic/Platt placeholder: monotonic mapping
    calibrated = max(0.0, min(1.0, 0.1 + 0.9*raw))
    return calibrated

def main():
    payload = json.loads(sys.stdin.read())
    score = combine(payload.get("scores", {}))
    tier = payload.get("tier", "core")
    thresholds = {"core":0.6, "pro":0.55, "enterprise":0.5}
    label = "action_required" if score >= thresholds.get(tier, 0.6) else "monitor"
    print(json.dumps({"ts": time.time(), "module": "meta.learner", "risk": score, "label": label, "tier": tier}))

if __name__ == "__main__":
    main()
