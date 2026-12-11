import subprocess
from pathlib import Path

from tests.host_tools import lua_path


LUA = lua_path("LUA54")
LUAC = lua_path("LUAC54")
ROOT = Path(__file__).resolve().parents[1]


def test_offline_dispatch_flow():
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_dispatch_test.lua"), str(ROOT)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=15,
    )
    assert "OFFLINE_DISPATCH_LUA_OK" in result.stdout


def test_offline_dispatch_compiles_and_loads():
    subprocess.run([str(LUAC), "-p", str(ROOT / "patches" / "lua" / "OfflineDispatch.lua")], check=True)
    assert "  OfflineDispatch = true,\n" in (ROOT / "patches" / "offline.lua").read_text(encoding="utf-8")
