import subprocess
from pathlib import Path

from tests.host_tools import lua_path

import pytest


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]


@pytest.mark.parametrize("case", [
    "resident-single", "resident-ten", "starter-ten", "limited-single", "limited-ten",
    "collector-guarantee", "free", "supplement", "missing-model", "validation",
    "legacy-replay", "records",
])
def test_offline_gacha_handlers(case, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_gacha_test.lua"), str(ROOT), case, str(tmp_path)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_GACHA_LUA_OK {case}" in result.stdout
