""" 
Copyright © 2024 Devin B. Royal.
All Rights reserved.
"""
import re
import sys
from pathlib import Path

# Simple secrets scanner - regex based. Use as a fast, first-pass check.
# Not a replacement for dedicated secret scanning tools.
SECRET_PATTERNS = [
    re.compile(r"AKIA[0-9A-Z]{16}"),  # AWS access key id
    re.compile(r"(?i)api[_-]?key\s*[:=]\s*['\"]?[0-9a-zA-Z-_=]{16,}"),
    re.compile(r"(?i)secret[_-]?key\s*[:=]\s*['\"]?[0-9a-zA-Z-_=]{8,}"),
    re.compile(r"-----BEGIN PRIVATE KEY-----"),
    re.compile(r"-----BEGIN RSA PRIVATE KEY-----"),
]

def scan(root: Path = Path('.')):
    findings = []
    for p in root.rglob('*'):
        if p.is_file() and p.suffix.lower() in ('.py', '.env', '.txt', '.yaml', '.yml', '.json', '.md'):
            try:
                text = p.read_text(encoding='utf-8', errors='ignore')
            except Exception:
                continue
            for pat in SECRET_PATTERNS:
                for m in pat.finditer(text):
                    findings.append((str(p), pat.pattern, m.group(0)[:200]))
    return findings

if __name__ == '__main__':
    root = Path(__file__).resolve().parents[1]
    finds = scan(root)
    if not finds:
        print('No obvious secrets detected (first-pass)')
        sys.exit(0)
    print('Possible secrets found:')
    for f in finds:
        print(f)
    sys.exit(2)
