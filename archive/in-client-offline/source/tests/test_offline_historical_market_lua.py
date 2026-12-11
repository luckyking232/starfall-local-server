import subprocess

import pytest

from tests.test_offline_historical_mini2_lua import LUA, ROOT, convert_original_bytecode


@pytest.fixture(scope="module")
def original_market_bytecode(tmp_path_factory):
    return convert_original_bytecode(
        ("Activity2ShopWindow", "ShopTokensTipsWindow", "ActivityDungeonService", "Net", "Handler", "MsgWaiter",
         "ActivityPlotService", "ActivityReturnService", "ShopService"),
        tmp_path_factory.mktemp("market-original-lua"),
    )


@pytest.mark.parametrize("case", [
    "original-flow", "lifecycle", "boundaries", "catalogue", "replay", "isolation", "install-retry", "cold-profile",
    "shared-confirmation", "adjacent-callbacks",
])
def test_original_historical_market(case, original_market_bytecode, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"historical-market-{case}", str(tmp_path), str(original_market_bytecode)],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"HISTORICAL_MARKET_OK {case}" in result.stdout
