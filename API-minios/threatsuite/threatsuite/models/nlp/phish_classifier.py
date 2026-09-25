# models/nlp/phish_classifier.py
#!/usr/bin/env python3
import sys, json, os, time
from typing import Dict

# Placeholder model: keyword/URL heuristics. Swap with HF transformer pipeline.
PHISH_KEYWORDS = ["verify your account", "urgent", "password", "login", "reset", "click here"]
SUSPICIOUS_TLDS = [".ru", ".tk", ".cn"]
BRAND_TERMS = ["java1kind", "threatshield", "yourbrand"]

def score_text(text: str) -> Dict:
    t = text.lower()
    kw_hits = sum(k in t for k in PHISH_KEYWORDS)
    brand_proximity = sum(b in t for b in BRAND_TERMS)
    url_hits = sum(ext in t for ext in SUSPICIOUS_TLDS)
    raw = 0.15*kw_hits + 0.25*url_hits + 0.2*brand_proximity
    score = max(0.0, min(1.0, raw))
    label = "phishing" if score >= 0.6 else "benign"
    return {"phish_score": score, "label": label, "kw_hits": kw_hits, "url_hits": url_hits, "brand_hits": brand_proximity}

def main():
    payload = sys.stdin.read() if not sys.argv[1:] else " ".join(sys.argv[1:])
    res = score_text(payload)
    print(json.dumps({"ts": time.time(), "module": "nlp.phish", "input_len": len(payload), **res}))

if __name__ == "__main__":
    main()
