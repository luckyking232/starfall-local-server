import subprocess
from pathlib import Path

from tests.host_tools import lua_path


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]


def test_offline_guild_handlers():
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_guild_test.lua"), str(ROOT)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "OFFLINE_GUILD_LUA_OK" in result.stdout


def test_offline_guild_is_loaded_by_external_loader():
    loader = (ROOT / "patches" / "offline.lua").read_text(encoding="utf-8")
    assert "  OfflineGuild = true,\n" in loader
