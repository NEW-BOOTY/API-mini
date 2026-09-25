# models/nlp/sentiment_toxicity.py
#!/usr/bin/env python3
import sys, json, time

NEG_WORDS = ["hate", "awful", "terrible", "scam", "fraud"]
POS_WORDS = ["love", "great", "awesome", "helpful", "thank"]
TOXIC_WORDS = ["idiot", "stupid", "dumb", "kill", "trash"]

def infer(text: str):
    t = text.lower()
    pos = sum(w in t for w in POS_WORDS)
    neg = sum(w in t for w in NEG_WORDS)
    tox = sum(w in t for w in TOXIC_WORDS)
    sentiment = (pos - neg)
    sent_score = max(0.0, min(1.0, 0.5 + sentiment*0.1))
    tox_score = max(0.0, min(1.0, tox*0.2))
    return {"sentiment": sent_score, "toxicity": tox_score}

def main():
    payload = sys.stdin.read() if not sys.argv[1:] else " ".join(sys.argv[1:])
    res = infer(payload)
    print(json.dumps({"ts": time.time(), "module": "nlp.sentiment_toxicity", **res}))

if __name__ == "__main__":
    main()
