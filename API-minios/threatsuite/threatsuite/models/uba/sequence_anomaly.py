# models/uba/sequence_anomaly.py
#!/usr/bin/env python3
import sys, json, time

# Placeholder: reconstruct sequence with autoencoder-like logic
def score_sequence(events):
    # events: list of {type, ts, ip_reputation, device_id_match}
    irregular = 0
    for e in events:
        irregular += (1.0 - float(e.get("device_id_match", 1.0))) * 0.4
        irregular += float(e.get("ip_reputation", 0.0)) * 0.3
    score = max(0.0, min(1.0, irregular / max(1, len(events))))
    return score

def main():
    payload = json.loads(sys.stdin.read())
    score = score_sequence(payload.get("events", []))
    label = "anomalous" if score >= 0.65 else "normal"
    print(json.dumps({"ts": time.time(), "module": "uba.sequence", "score": score, "label": label}))

if __name__ == "__main__":
    main()
