# models/nlp/impersonation_detector.py
#!/usr/bin/env python3
import sys, json, time

def edit_distance(a, b):
    dp = [[i+j if i*j==0 else 0 for j in range(len(b)+1)] for i in range(len(a)+1)]
    for i in range(1, len(a)+1):
        dp[i][0] = i
    for j in range(1, len(b)+1):
        dp[0][j] = j
    for i in range(1, len(a)+1):
        for j in range(1, len(b)+1):
            dp[i][j] = min(
                dp[i-1][j] + 1,
                dp[i][j-1] + 1,
                dp[i-1][j-1] + (0 if a[i-1]==b[j-1] else 1)
            )
    return dp[-1][-1]

def spoof_score(handle, brand_aliases):
    handle_l = handle.lower()
    min_ed = min(edit_distance(handle_l, b.lower()) for b in brand_aliases)
    return max(0.0, min(1.0, 1.0 - (min_ed / max(len(handle_l), 1))))

def main():
    payload = json.loads(sys.stdin.read())
    handle = payload["handle"]
    aliases = payload.get("aliases", ["java1kind", "threatshield", "yourbrand"])
    score = spoof_score(handle, aliases)
    label = "impersonation_suspected" if score >= 0.7 else "benign"
    print(json.dumps({"ts": time.time(), "module": "nlp.impersonation", "score": score, "label": label, "handle": handle}))

if __name__ == "__main__":
    main()
