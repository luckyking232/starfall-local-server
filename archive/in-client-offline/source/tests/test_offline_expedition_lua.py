import subprocess
from pathlib import Path

from tests.host_tools import lua_path

import pytest


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]


@pytest.mark.parametrize("case", [
    "startup", "info", "formation", "prepare", "new-challenge", "first-receipt",
    "final-receipt", "reward", "restart", "unverified-snapshot",
    "window", "window-replaced", "window-covered", "window-closed", "window-background",
    "window-reward",
])
def test_offline_expedition_evidence_boundary(case, tmp_path):
    result = subprocess.run(
        [
            str(LUA),
            str(ROOT / "tests" / "lua" / "offline_bootstrap_test.lua"),
            str(ROOT),
            f"expedition-{case}",
            str(tmp_path),
        ],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_EXPEDITION_BOUNDARY_OK {case}" in result.stdout


def test_offline_expedition_is_loaded_by_external_loader():
    loader = (ROOT / "patches" / "offline.lua").read_text(encoding="utf-8")
    assert "  OfflineExpedition = true,\n" in loader
