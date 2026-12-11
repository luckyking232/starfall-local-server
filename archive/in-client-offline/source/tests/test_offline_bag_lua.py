import subprocess
from pathlib import Path

from tests.host_tools import lua_path

import pytest


LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "outputs/game-source-134405"


@pytest.mark.parametrize("case", ["currency", "choice", "job", "batch", "invalid", "ownership", "energy", "pending", "recovery", "replay", "protocol-range", "sequence-normalization"])
def test_offline_bag_transactions(case):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bag_test.lua"), str(ROOT), str(GAME), case],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_BAG_OK {case}" in result.stdout
