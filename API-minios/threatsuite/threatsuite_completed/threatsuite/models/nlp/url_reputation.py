# models/nlp/url_reputation.py
#!/usr/bin/env python3
import sys, json, time, re
BAD_HOSTS = ["bit.ly", "tinyurl.com", "drive.google.com", "dropbox.com"]
LOOKALIKES = ["paypa1.com", "microsof7.com", "g00gle.com"]

def analyze(text):
  urls = re.findall(r'https?://[^\s]+', text)
  rep_hits = sum(any(bad in u for bad in BAD_HOSTS) for u in urls)
  lookalike_hits = sum(any(ll in u for ll in LOOKALIKES) for u in urls)
  score = max(0.0, min(1.0, 0.3*rep_hits + 0.5*lookalike_hits + 0.1*len(urls)))
  return {"urls": urls, "reputation_score": score, "lookalike_hits": lookalike_hits, "rep_hits": rep_hits}

def main():
  payload = sys.stdin.read()
  res = analyze(payload)
  label = "risky_url" if res["reputation_score"] >= 0.6 else "benign_url"
  print(json.dumps({"ts": time.time(), "module": "nlp.urlrep", "label": label, **res}))

if __name__ == "__main__":
  main()
