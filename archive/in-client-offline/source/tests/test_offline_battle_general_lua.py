import subprocess
from pathlib import Path

from tests.host_tools import SUPPORT, lua_path


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "outputs" / "game-source-134405"
RUNTIME = SUPPORT


def test_offline_battle_general_flow():
    result = subprocess.run(
        [
            str(LUA),
            str(ROOT / "tests" / "lua" / "offline_battle_general_test.lua"),
            str(ROOT),
            str(GAME),
            str(RUNTIME),
        ],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "OFFLINE_BATTLE_GENERAL_LUA_OK" in result.stdout
