import subprocess
from pathlib import Path

from tests.host_tools import SUPPORT, lua_path


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]


def test_offline_battle_flow():
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_battle_test.lua"), str(ROOT)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "OFFLINE_BATTLE_LUA_OK" in result.stdout


def test_native_card_data_prepare():
    game = ROOT / "outputs" / "game-source-134405"
    runtime = SUPPORT
    result = subprocess.run(
        [
            str(LUA),
            str(ROOT / "tests" / "lua" / "offline_native_prepare_test.lua"),
            str(ROOT),
            str(game),
            str(runtime),
        ],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "NATIVE_PREPARE_OK" in result.stdout
