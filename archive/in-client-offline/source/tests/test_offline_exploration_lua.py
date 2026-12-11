import subprocess
from pathlib import Path

from tests.host_tools import lua_path


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "outputs" / "game-source-134405"


def test_offline_exploration_flow():
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_exploration_test.lua"), str(ROOT), str(GAME)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "OFFLINE_EXPLORATION_LUA_OK" in result.stdout


def test_offline_exploration_is_loaded_by_external_loader():
    loader = (ROOT / "patches" / "offline.lua").read_text(encoding="utf-8")
    bootstrap = (ROOT / "patches" / "lua" / "OfflineBootstrap.lua").read_text(encoding="utf-8")
    assert "  OfflineExploration = true,\n" in loader
    assert "offline.exploration" in bootstrap
    assert "pairs(exploration.handlers)" in bootstrap
