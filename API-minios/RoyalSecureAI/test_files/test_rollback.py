from Resilient_Installer_Verification_Algorithms.rollback_installer import rollback_aware_installer
install_steps = [{"id": 1, "type": "file_copy", "source": "source.txt", "file": "dest.txt"}]
system_state = {"dir": "install_dir/"}
success, log = rollback_aware_installer(install_steps, system_state)
print("Success:", success, "Log:", log)
