import os
from Self-Healing_Security_Algorithms.vulnerability_patcher import vulnerability_patcher
system_state = {"root_path": "test_files/"}
patch_database = {"file1.txt": "Patched content"}
vulnerability_patcher(system_state, patch_database)
