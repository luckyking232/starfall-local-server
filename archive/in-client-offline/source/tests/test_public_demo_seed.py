import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

from google.protobuf import descriptor_pb2, descriptor_pool, json_format, message_factory
import pytest


ROOT = Path(__file__).resolve().parents[1]
REPRODUCTION = Path(os.environ.get("STARFALL_REPRO_SUPPORT", ROOT.parent / "reproduction"))
DESCRIPTOR = REPRODUCTION / "protocol/descriptor.json"
RESPONSES = {
    "EnterGameRsp": "EnterGameRsp",
    "GetSceneInfoRsp": "GetSceneInfoRsp",
    "GetSceneInfoHomeRsp": "GetSceneInfoRsp",
    "GetChapterStageRsp": "GetChapterStageRsp",
    "GetAllCardsRsp": "GetAllCardsRsp",
    "GetItemsRsp": "GetItemsRsp",
    "GetCardAllTeamRsp": "GetCardAllTeamRsp",
}


@pytest.fixture(scope="module")
def prepared_config():
    path = Path(os.environ.get("STARFALL_DEMO_CONFIG", ROOT / "outputs/game-source-134405"))
    assert (path / "CardData.lua").is_file(), "run reproduce.py prepare or set STARFALL_DEMO_CONFIG"
    return path


def run_seed(output, config, descriptor=DESCRIPTOR):
    return subprocess.run(
        [sys.executable, "-B", "-m", "tools.public_demo_seed", "--schema", str(descriptor),
         "--config", str(config), "--output", str(output)],
        cwd=ROOT, capture_output=True, text=True, encoding="utf-8", timeout=90,
    )


def build(tmp_path, config):
    output = tmp_path / "StarfallOffline/archive"
    completed = run_seed(output, config)
    assert completed.returncode == 0, completed.stderr
    return output


@pytest.fixture(scope="module")
def seed(tmp_path_factory, prepared_config):
    return build(tmp_path_factory.mktemp("public-demo"), prepared_config)


@pytest.fixture(scope="module")
def decoded(seed):
    descriptor = json_format.Parse(DESCRIPTOR.read_text(encoding="utf-8"), descriptor_pb2.FileDescriptorProto())
    pool = descriptor_pool.DescriptorPool()
    pool.Add(descriptor)
    return {
        alias: message_factory.GetMessageClass(pool.FindMessageTypeByName(name)).FromString(
            (seed / f"{alias}.pb").read_bytes()
        )
        for alias, name in RESPONSES.items()
    }


def test_manifest_and_reproducible_output(seed, tmp_path, prepared_config):
    manifest = json.loads((seed / "manifest.json").read_text(encoding="utf-8"))
    assert manifest["source"] == "synthetic_public_demo" and manifest["localSimulation"] is True
    assert manifest["resource_version"] == "134405862109014364"
    assert manifest["schema_sha256"] == hashlib.sha256(DESCRIPTOR.read_bytes()).hexdigest()
    assert {entry["name"]: entry["message"] for entry in manifest["responses"]} == RESPONSES
    for entry in manifest["responses"]:
        raw = (seed / f"{entry['name']}.pb").read_bytes()
        assert entry["bytes"] == len(raw)
        assert entry["sha256"] == hashlib.sha256(raw).hexdigest()
    assert {path.name for path in seed.iterdir()} == {
        "manifest.json", *(f"{alias}.pb" for alias in RESPONSES)
    }
    second = build(tmp_path, prepared_config)
    assert {path.name: path.read_bytes() for path in seed.iterdir()} == {
        path.name: path.read_bytes() for path in second.iterdir()
    }


def test_owner_ids_cards_and_config_values(decoded):
    enter = decoded["EnterGameRsp"]
    assert enter.actorExist and enter.actor.name == "本地演示档"
    assert enter.actor.uin > 2**53 and enter.actor.level == 1
    cards = decoded["GetAllCardsRsp"].cardList
    assert [card.cardId for card in cards] == [10000117, 10000227]
    assert len({card.cardUid for card in cards}) == 2
    assert all(card.cardUid > 2**53 for card in cards)
    assert [card.fashionId for card in cards] == [12001171, 12002271]
    assert [dict(card.skill2Level) for card in cards] == [
        {41011117: 1, 41012117: 1, 41013117: 1}, {41011227: 1, 41012227: 1, 41013227: 1},
    ]
    assert [(row.power, row.attributes[40000102], row.attributes[40000103]) for row in cards] == [
        (1061, 1486, 120), (1072, 1511, 122),
    ]
    team, = decoded["GetCardAllTeamRsp"].teams
    assert team.teamId == 1 and list(team.cardIds) == [cards[0].cardId]
    items = decoded["GetItemsRsp"].items
    assert {row.itemId: row.count for row in items}[21000004] == 100
    assert len({row.itemUid for row in items}) == len(items)
    assert all(row.uin == enter.actor.uin for row in (*cards, *items, team))


def test_home_main_and_chapter_share_one_progress(decoded):
    main, = decoded["GetSceneInfoRsp"].sceneInfos
    home_main, tower = decoded["GetSceneInfoHomeRsp"].sceneInfos
    chapter, = decoded["GetChapterStageRsp"].sceneChapters
    assert main == home_main and chapter == main.curChapterInfo
    assert (main.sceneType, main.currentChapter, main.currentStage) == (1, 50000101, 50110102)
    assert (tower.sceneType, tower.currentChapter, tower.currentStage) == (2, 50000201, 50120101)
    assert main.currentStageOpen and not tower.unlocked
    prior, = chapter.stages
    assert prior.uin == decoded["EnterGameRsp"].actor.uin
    assert (prior.stageId, prior.hpPercent, main.totalPassed) == (50110101, 10000, 1)


@pytest.mark.parametrize("filename", [None, "profile.json", "profile.json.bak", "profile.json.tmp"])
def test_existing_archive_directory_is_preserved(tmp_path, filename):
    output = tmp_path / "StarfallOffline/archive"
    output.mkdir(parents=True)
    if filename:
        (output / filename).write_bytes(b"existing content")
    failed = run_seed(output, tmp_path)
    assert failed.returncode == 2 and "already exists" in failed.stderr
    assert {p.name: p.read_bytes() for p in output.iterdir()} == (
        {filename: b"existing content"} if filename else {}
    )


def test_invalid_descriptor_refused(tmp_path):
    output = tmp_path / "StarfallOffline/archive"
    wrong = tmp_path / "wrong-descriptor.json"
    wrong.write_text("{}", encoding="utf-8")
    failed = run_seed(output, tmp_path, wrong)
    assert failed.returncode == 2 and "descriptor" in failed.stderr
    assert not output.exists()


def test_missing_config_refused(tmp_path):
    output = tmp_path / "StarfallOffline/archive"
    failed = run_seed(output, tmp_path)
    assert failed.returncode == 2 and "frozen Lua" in failed.stderr
    assert not output.exists()


def test_corrupt_card_config_refused(seed, prepared_config, tmp_path):
    manifest = json.loads((seed / "manifest.json").read_text(encoding="utf-8"))
    config = tmp_path / "frozen-config"
    config.mkdir()
    for name in manifest["frozen_lua_modules"]:
        if name != "BaseCard.lua":
            shutil.copyfile(prepared_config / name, config / name)
    (config / "BaseCard.lua").write_text("BaseCard = {}\n", encoding="utf-8")
    output = tmp_path / "StarfallOffline/archive"
    failed = run_seed(output, config)
    assert failed.returncode == 2 and "BaseCard missing matching row 10000117" in failed.stderr
    assert not output.exists()


def test_real_archive_consumer_reads_generated_wire(seed, prepared_config):
    script = r"""
local root, config, seed = arg[1], arg[2], arg[3]
package.path = root .. "/patches/lua/?.lua"
local original = dofile(config .. "/Proto.lua")
local parser = dofile(config .. "/Protoc.lua")
local pb, protoc = dofile(root .. "/tests/lua/music_host_pb.lua")(parser)
assert(protoc:load(original.Schema))
pb.option("use_default_values")
package.loaded.pb = pb
local archive = require("OfflineArchive").new(seed)
assert(archive.available and archive.active)
local profile, changed = archive:seed_profile({})
assert(changed and profile.actor.name == "本地演示档" and profile.actor.uin > 9007199254740992)
assert(profile.archiveImported and profile.archiveHomeImported and profile.archiveExtendedImported)
assert(profile.cardList[1].uin == profile.actor.uin and profile.cardList[1].cardUid > 9007199254740992)
assert(profile.cardList[1].attributes[40000102] > 0 and profile.cardList[1].power > 0)
assert(profile.teams[1].cardIds[1] == profile.cardList[1].cardId)
assert(profile.items[1].uin == profile.actor.uin and profile.sceneInfos[2].sceneType == 2)
assert(profile.sceneInfos[1].curChapterInfo.stageOpenProgress == profile.chapters[50000101].stageOpenProgress)
profile.items[1].count = 42
profile.teams[1].cardIds[1] = profile.cardList[2].cardId
local _, reseeded = archive:seed_profile(profile)
assert(not reseeded and profile.items[1].count == 42 and profile.teams[1].cardIds[1] == profile.cardList[2].cardId)
print("PUBLIC_DEMO_ARCHIVE_OK")
"""
    lua = os.environ.get("LUA54") or shutil.which("lua5.4") or shutil.which("lua54")
    assert lua, "set LUA54 to the Lua 5.4 executable"
    result = subprocess.run(
        [lua, "-", str(ROOT), str(prepared_config), str(seed)],
        cwd=ROOT, input=script.encode(), capture_output=True, timeout=60,
    )
    assert result.returncode == 0, result.stderr.decode("utf-8", errors="replace")
    assert b"PUBLIC_DEMO_ARCHIVE_OK" in result.stdout
