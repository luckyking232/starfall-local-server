import subprocess
from pathlib import Path

import pytest

from tests.test_offline_arena_solver_lua import original_host_bytecode  # noqa: F401
from tests.host_tools import lua_path


ROOT = Path(__file__).resolve().parents[1]
LUA = lua_path("LUA54")


def run_arena(case, profile_path, modules):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"arena-{case}", str(profile_path), str(modules)],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_ARENA_{case.upper()}_OK" in result.stdout


@pytest.mark.parametrize("case", [
    "win", "loss", "formation", "building", "out-of-order", "cancel", "stale", "stale-input", "deadline",
    "codec", "write-fail", "write-after-copy", "response-lost", "corrupt", "crash-after-prepare",
    "crash-during-solve", "stale-view", "committed-hidden", "mixed-records", "normal-hidden",
    "write-recovered-reopened", "committed-stale-session", "committed-reopened",
    "native-lifecycle",
])
def test_original_arena_practice(case, tmp_path, original_host_bytecode):  # noqa: F811
    run_arena(case, tmp_path, original_host_bytecode)
    if case == "win":
        run_arena("cold", tmp_path, original_host_bytecode)
    if case.startswith("crash-"):
        run_arena("pending-cold", tmp_path, original_host_bytecode)
