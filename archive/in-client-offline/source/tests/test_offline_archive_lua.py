import subprocess
from pathlib import Path

from tests.host_tools import lua_path


LUA = lua_path("LUA54")
LUAC = lua_path("LUAC54")
ROOT = Path(__file__).resolve().parents[1]


def test_offline_archive_preserves_wire_and_seeds_only_complete_profile():
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_archive_test.lua"), str(ROOT)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "OFFLINE_ARCHIVE_LUA_OK" in result.stdout


def test_offline_archive_compiles():
    subprocess.run([str(LUAC), "-p", str(ROOT / "patches" / "lua" / "OfflineArchive.lua")], check=True)
