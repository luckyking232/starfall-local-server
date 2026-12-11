import subprocess
from pathlib import Path

from tests.host_tools import lua_path


LUA = lua_path("LUA54")
LUAC = lua_path("LUAC54")
ROOT = Path(__file__).resolve().parents[1]


def test_external_loader_switches_and_fallback():
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_loader_test.lua"), str(ROOT)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "OFFLINE_EXTERNAL_LOADER_OK" in result.stdout


def test_external_loader_compiles():
    subprocess.run([str(LUAC), "-p", str(ROOT / "patches" / "offline.lua")], check=True)
