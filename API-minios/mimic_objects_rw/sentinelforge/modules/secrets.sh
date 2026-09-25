# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

#!/bin/bash
source .env
mkdir -p raw_data/secrets

# Python Entropy & Regex Engine
cat << 'PY' > lib/entropy_scanner.py
import re, math, sys, os

def calc_entropy(data):
    if not data: return 0
    entropy = 0
    for x in range(256):
        p_x = float(data.count(chr(x)))/len(data)
        if p_x > 0: entropy += - p_x * math.log(p_x, 2)
    return entropy

REGEX_LIST = [
    r'(?i)aws[_-]?key', r'(?i)api[_-]?key', r'(?i)bearer', r'[a-zA-Z0-9_-]{40}'
]

def scan_dir(path):
    for root, _, files in os.walk(path):
        for f in files:
            with open(os.path.join(root, f), 'rb') as fd:
                content = fd.read().decode('utf-8', 'ignore')
                for r in REGEX_LIST:
                    if re.search(r, content):
                        print(f"[!] Found potential secret in {f} via Regex")
                if calc_entropy(content) > 4.5:
                    print(f"[*] High entropy detected in {f}")
scan_dir('.')
PY

python3 lib/entropy_scanner.py > raw_data/secrets/custom_scan.log

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
