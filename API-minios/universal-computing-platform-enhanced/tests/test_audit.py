# Copyright © 2026, Devin B. Royal. All rights reserved.

from pathlib import Path

from ucp.core.audit import audit_project


def test_audit_passes_clean_tree(tmp_path):
    (tmp_path / "ucp").mkdir()
    (tmp_path / "ucp" / "module.py").write_text("print('ok')\n", encoding="utf-8")
    result = audit_project(tmp_path)
    assert result["status"] == "pass"
    assert result["file_count"] == 1


def test_audit_blocks_private_keys(tmp_path):
    key_dir = tmp_path / "data" / "keys"
    key_dir.mkdir(parents=True)
    (key_dir / "ed25519_private.pem").write_text("PRIVATE", encoding="utf-8")
    result = audit_project(tmp_path)
    assert result["status"] == "fail"
    assert any(f["code"] == "private_key_material" for f in result["findings"])

# Copyright © 2026, Devin B. Royal. All rights reserved.
