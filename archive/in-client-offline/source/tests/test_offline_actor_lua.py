import subprocess
from pathlib import Path

from tests.host_tools import lua_path

import pytest


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]


@pytest.mark.parametrize(
    "case", [
        "settings", "detail", "birthday", "fashion", "head", "retained-portrait",
        "retained-frame", "guide", "items", "sync-receipt", "rename", "rename-ascii-limit", "rename-cjk-limit",
    ]
)
def test_offline_actor_transactions(case):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_actor_test.lua"), str(ROOT), case],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_ACTOR_LUA_OK {case}" in result.stdout
