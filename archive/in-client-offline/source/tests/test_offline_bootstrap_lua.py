import subprocess
from pathlib import Path

from tests.host_tools import lua_path

import pytest


LUAC = lua_path("LUAC54")
LUA = lua_path("LUA54")
ROOT = Path(__file__).resolve().parents[1]


def test_offline_bootstrap_lua_flow():
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_bootstrap_test.lua"), str(ROOT)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "OFFLINE_BOOTSTRAP_LUA_OK" in result.stdout


@pytest.mark.parametrize("case", ["sync-interleave", "archive-item-restart", "bag-consumers", "chapter-reward-consumers"])
def test_offline_item_delivery(case):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_bootstrap_test.lua"), str(ROOT), case],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_ITEM_DELIVERY_OK {case}" in result.stdout


@pytest.mark.parametrize("case", ["add", "raise", "multilevel", "equal", "equal-after-level",
                                  "experience", "deterministic", "materials", "legacy-replay"])
def test_offline_badge_evidence_boundary(case, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests" / "lua" / "offline_bootstrap_test.lua"), str(ROOT),
         f"badge-{case}", str(tmp_path)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_ITEM_DELIVERY_OK badge-{case}" in result.stdout


@pytest.mark.parametrize("case", ["normal", "grade-limit", "inventory-limit", "another-card", "unusable-stacks",
                                   "negative-stack", "validation", "deferred", "missing-full-rule",
                                   "transaction-failure", "replay"])
def test_offline_owned_card_choice(case, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"owned-card-{case}", str(tmp_path)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_ITEM_DELIVERY_OK owned-card-{case}" in result.stdout


@pytest.mark.parametrize("case", [
    "both-prepare", "normal-prepare", "activity-prepare", "alternate-slot",
    "direct-win", "direct-loss", "direct-abort", "old-prepared-challenge",
    "legal", "insufficient", "result-replay", "processed-replay", "prepare-replay",
    "wrong-scene", "mismatched-prepare",
])
def test_offline_battle_reward_evidence(case, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"battle-reward-{case}", str(tmp_path)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_BATTLE_REWARD_EVIDENCE_OK {case}" in result.stdout


@pytest.mark.parametrize("case", [
    "new-draw", "unknown-mode", "records", "snapshot-archive", "snapshot-local",
    "snapshot-empty", "replay-new-cache", "replay-existing-cache",
    "replay-duplicate", "replay-corrupt-empty", "replay-corrupt-item",
    "replay-corrupt-card", "replay-corrupt-later-item", "replay-corrupt-tuple-type",
    "replay-corrupt-count", "replay-corrupt-uid",
    "replay-corrupt-change-item", "replay-corrupt-pool", "replay-corrupt-pool-row",
    "replay-corrupt-response-map", "replay-corrupt-control-field", "replay-duplicate-default-uid",
    "replay-corrupt-sparse-drops",
])
def test_offline_gacha_evidence_wire(case, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"gacha-{case}", str(tmp_path)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_GACHA_WIRE_OK {case}" in result.stdout


@pytest.mark.parametrize("case", [
    "growth", "reward", "reward-uid", "focus", "events", "event-config", "migration", "boundaries", "noop-replay",
])
def test_offline_card_collection(case, tmp_path):
    result = subprocess.run(
        [str(LUA), str(ROOT / "tests/lua/offline_bootstrap_test.lua"), str(ROOT),
         f"collection-{case}", str(tmp_path)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"OFFLINE_CARD_COLLECTION_OK {case}" in result.stdout


def test_offline_sources_compile():
    for name in ("LoginScriptList.lua", "OfflineBootstrap.lua", "OfflineArchive.lua", "OfflineChapterRewards.lua",
                 "OfflineBag.lua", "OfflineGacha.lua", "OfflineCardCollection.lua", "OfflineMusicPreferences.lua"):
        subprocess.run([str(LUAC), "-p", str(ROOT / "patches" / "lua" / name)], check=True)
