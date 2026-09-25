# models/uba/isolation_forest_detector.py
#!/usr/bin/env python3
import sys, json, time, math, random

# Placeholder: statistical z-score anomaly using rolling baselines
def anomaly_score(features):
    # features = {"geo_velocity": km_per_hr, "device_entropy": float, "mfa_anomaly": 0/1}
    gv = features.get("geo_velocity", 0.0)
    de = features.get("device_entropy", 0.0)
    mfa = features.get("mfa_anomaly", 0)
    raw = 0.002*gv + 0.3*de + 0.4*mfa
    return max(0.0, min(1.0, raw))

def main():
    data = sys.stdin.read()
    feats = json.loads(data)
    score = anomaly_score(feats)
    label = "anomalous" if score >= 0.7 else "normal"
    print(json.dumps({"ts": time.time(), "module": "uba.iforest", "score": score, "label": label, "features": feats}))

if __name__ == "__main__":
    main()
