import subprocess

import pytest

from tests.test_offline_bag_lua import GAME, LUA, ROOT


@pytest.mark.parametrize("case", [
    "unpassed", "crossed", "replay", "ordering", "provenance", "foreign-battle", "legacy-battle-replay",
    "terminal", "old-archive",
    "invalid-reward", "ownership", "transaction-rollback", "configuration",
])
def test_offline_chapter_reward_transactions(case):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_chapter_rewards_test.lua"), str(ROOT), str(GAME), case],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_CHAPTER_REWARDS_OK {case}" in result.stdout
