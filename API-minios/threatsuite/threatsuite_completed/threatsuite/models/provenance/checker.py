# models/provenance/checker.py
#!/usr/bin/env python3
import sys, json, time, hashlib

def check(meta):
    src = meta.get("source_url","")
    watermark = meta.get("watermark_valid", True)
    hash_ok = meta.get("hash_ok", True)
    chain = hashlib.sha256((src + str(watermark) + str(hash_ok)).encode()).hexdigest()
    authenticity = 1.0 if (watermark and hash_ok) else 0.3
    return {"authenticity": authenticity, "chain_hash": chain}

def main():
    meta = json.loads(sys.stdin.read())
    res = check(meta)
    print(json.dumps({"ts": time.time(), "module": "prov.check", **res}))

if __name__ == "__main__":
    main()
