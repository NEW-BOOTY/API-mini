# /*
# * Copyright © Devin B. Royal. All Rights Reserved. | Status: Active Engineering
# */

import json, os, sys, re

FINDINGS_DIR = "raw_data"
QUEUE_FILE = "config/dynamic_queue.txt"
SEEN_PATHS = "config/seen_paths.log"

def extract_context():
    new_targets = set()
    # Parse Nuclei/ZAP results for new endpoints/params
    for root, _, files in os.walk(FINDINGS_DIR):
        for file in files:
            if file.endswith(".json"):
                try:
                    with open(os.path.join(root, file), 'r') as f:
                        data = json.load(f)
                        # Logic to find URLs in JSON output
                        matches = re.findall(r'https?://[^\s<>"]+|/[a-zA-Z0-9./_-]+', str(data))
                        for m in matches:
                            new_targets.add(m)
                except: pass
    
    # Filter and Queue
    with open(QUEUE_FILE, "a") as q:
        for t in new_targets:
            q.write(f"{t}\n")

if __name__ == "__main__":
    extract_context()

# /*
# * End Copyright © Devin B. Royal. All Rights Reserved.
# */
