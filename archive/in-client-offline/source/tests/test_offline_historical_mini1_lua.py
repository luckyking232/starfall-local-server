import subprocess

import pytest

from tests.test_offline_historical_mini2_lua import LUA, ROOT, convert_original_bytecode


@pytest.fixture(scope="module")
def original_mini1_bytecode(tmp_path_factory):
    names = (
        "ActivityMiniGameWindow", "Activity1_MiniGameController", "Activity1_MiniGameService",
        "ActivityMiniGameCountdownWindow", "ActivityMiniGameEndTipsWindow", "ActivityMiniGameSubmitWindow",
        "ActivityMiniGameMainWindow", "ActivityMiniGameRecordWindow", "ActivityMiniGameTaskWindow",
        "ActivityDungeonService",
    )
    return convert_original_bytecode(names, tmp_path_factory.mktemp("mini1-original-lua"))


@pytest.mark.parametrize("case", ["natural", "exit", "boundaries", "rollback", "isolation", "install-retry", "cold-profile",
                                  "stale-result", "deferred-countdown", "delayed-submit", "stale-countdown-ready"])
def test_original_mini1_historical_mode(case, original_mini1_bytecode, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"historical-mini1-{case}", str(tmp_path), str(original_mini1_bytecode)],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"HISTORICAL_MINI1_OK {case}" in result.stdout
