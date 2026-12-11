import subprocess
from pathlib import Path

from tests.host_tools import lua_path

ROOT = Path(__file__).resolve().parents[1]
LUA = lua_path("LUA54")


def run_world_boss(case, directory):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"world-boss-{case}", str(directory)],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_WORLD_BOSS_{case.upper()}_OK" in result.stdout


def test_original_world_boss_services(tmp_path):
    run_world_boss("services", tmp_path)
