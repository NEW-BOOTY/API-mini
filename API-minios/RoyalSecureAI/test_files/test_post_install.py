import os, hashlib
from Resilient_Installer_Verification_Algorithms.post_install_validator import post_install_validator
expected_files = [{"name": "app1.txt", "checksum": hashlib.sha256(b"Test").hexdigest()}]
expected_permissions = {"app1.txt": "644"}
services = ["mock_service"]
results = post_install_validator("install_dir", expected_files, expected_permissions, services)
print("Results:", results)
