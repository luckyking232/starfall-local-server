import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

from google.protobuf import descriptor_pb2, descriptor_pool, json_format, message_factory
import pytest

from tools import public_demo_seed


ROOT = Path(__file__).resolve().parents[1]
REPRODUCTION = Path(os.environ.get("STARFALL_REPRO_SUPPORT", ROOT.parent / "reproduction"))
DESCRIPTOR = REPRODUCTION / "protocol/descriptor.json"
CONFIG_LOCK = ROOT / "tools/public_demo_config-lock.json"
CONFIG_BRIDGE = ROOT / "tools/public_demo_config.lua"
RESPONSES = {
    "EnterGameRsp": "EnterGameRsp",
    "GetSceneInfoRsp": "GetSceneInfoRsp",
    "GetSceneInfoHomeRsp": "GetSceneInfoRsp",
    "GetChapterStageRsp": "GetChapterStageRsp",
    "GetAllCardsRsp": "GetAllCardsRsp",
    "GetItemsRsp": "GetItemsRsp",
    "GetCardAllTeamRsp": "GetCardAllTeamRsp",
}
DEMO_UIN = 9_007_199_254_742_201
DEMO_CARD_UIDS = [9_007_199_254_743_201, 9_007_199_254_743_202]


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
    lock_bytes = CONFIG_LOCK.read_bytes()
    locked = json.loads(lock_bytes)["modules"]
    assert manifest["frozen_lua_lock_sha256"] == hashlib.sha256(lock_bytes).hexdigest()
    assert manifest["frozen_lua_modules"] == sorted(locked)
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
    assert enter.actor.uin == DEMO_UIN
    cards = decoded["GetAllCardsRsp"].cardList
    assert [card.cardId for card in cards] == [10000117, 10000227]
    assert len({card.cardUid for card in cards}) == 2
    assert all(card.cardUid > 2**53 for card in cards)
    assert [card.cardUid for card in cards] == DEMO_CARD_UIDS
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


@pytest.fixture
def config_copy(seed, prepared_config, tmp_path):
    manifest = json.loads((seed / "manifest.json").read_text(encoding="utf-8"))
    config = tmp_path / "frozen-config"
    config.mkdir()
    for name in manifest["frozen_lua_modules"]:
        shutil.copyfile(prepared_config / name, config / name)
    return config


def test_corrupt_card_config_refused(config_copy, tmp_path):
    (config_copy / "BaseCard.lua").write_text("BaseCard = {}\n", encoding="utf-8")
    output = tmp_path / "StarfallOffline/archive"
    failed = run_seed(output, config_copy)
    assert failed.returncode == 2 and "BaseCard.lua" in failed.stderr
    assert not output.exists()


def test_same_shape_card_calculator_refused_before_lua(config_copy, tmp_path, monkeypatch):
    with (config_copy / "CardData.lua").open("ab") as stream:
        stream.write(b"""
local frozen_calculator = CardData.CalculatorCardAttr
function CardData.CalculatorCardAttr(...)
  local result = frozen_calculator(...)
  local hp = ProtoEnum.ATTR_ID.MAX_HP
  result[hp] = result[hp] + 1000
  return result
end
""")

    def unexpected_lua(*args, **kwargs):
        pytest.fail("Lua was launched with a same-shape tampered CardData")

    monkeypatch.setattr(public_demo_seed.subprocess, "run", unexpected_lua)
    output = tmp_path / "StarfallOffline/archive"
    with pytest.raises(ValueError, match=r"CardData\.lua.*SHA-256"):
        public_demo_seed.generate_seed(DESCRIPTOR, config_copy, output)
    assert not output.exists()


def test_same_shape_attribute_table_refused(config_copy, tmp_path):
    with (config_copy / "BaseAttribute.lua").open("ab") as stream:
        stream.write(b"\nBaseAttribute[40000102].power = BaseAttribute[40000102].power + 10\n")
    output = tmp_path / "StarfallOffline/archive"
    failed = run_seed(output, config_copy)
    assert failed.returncode == 2 and "BaseAttribute.lua" in failed.stderr and "SHA-256" in failed.stderr
    assert not output.exists()


def test_missing_locked_config_refused(config_copy, tmp_path):
    (config_copy / "BaseSkillLevelUp.lua").unlink()
    output = tmp_path / "StarfallOffline/archive"
    failed = run_seed(output, config_copy)
    assert failed.returncode == 2 and "frozen Lua module is missing: BaseSkillLevelUp.lua" in failed.stderr
    assert not output.exists()


def test_lua_bridge_refuses_unlocked_split_module(config_copy):
    # Exercise the Lua searcher directly. The Python entry point rejects this edited main
    # table first, so normal generation cannot reach the injected require.
    (config_copy / "BaseCardPart0.lua").write_text("return {}\n", encoding="utf-8")
    with (config_copy / "BaseCard.lua").open("ab") as stream:
        stream.write(b'\nrequire("BaseCardPart0")\n')
    modules = json.loads(CONFIG_LOCK.read_bytes())["modules"]
    sources = b"".join(
        f"{Path(name).stem} {(config_copy / name).read_bytes().hex()}\n".encode("ascii")
        for name in modules
    )
    lua = os.environ.get("LUA54") or shutil.which("lua5.4") or shutil.which("lua54")
    assert lua, "set LUA54 to the Lua 5.4 executable"
    result = subprocess.run(
        [lua, "-E", str(CONFIG_BRIDGE), str(config_copy)],
        cwd=config_copy, input=sources, capture_output=True, timeout=60,
    )
    assert result.returncode != 0 and b"refusing unlocked Lua module: BaseCardPart0" in result.stderr


def test_interrupted_write_never_exposes_archive(tmp_path, prepared_config, monkeypatch):
    output = tmp_path / "StarfallOffline/archive"
    original_open = Path.open

    def interrupted(path, mode="r", *args, **kwargs):
        if mode == "xb" and path.name == "GetItemsRsp.pb":
            raise KeyboardInterrupt
        return original_open(path, mode, *args, **kwargs)

    with monkeypatch.context() as patch:
        patch.setattr(Path, "open", interrupted)
        with pytest.raises(KeyboardInterrupt):
            public_demo_seed.generate_seed(DESCRIPTOR, prepared_config, output)

    run_archive_consumer(output, prepared_config, b"assert(not archive.available and not archive.active)")
    assert list(output.parent.iterdir()) == []
    assert build(tmp_path, prepared_config) == output


def test_late_empty_directory_is_not_replaced(tmp_path, prepared_config, monkeypatch):
    output = tmp_path / "StarfallOffline/archive"
    original_open = Path.open

    def concurrent_creator(path, mode="r", *args, **kwargs):
        if mode == "xb" and path.name == "manifest.json" and path.parent != output:
            output.mkdir()
        return original_open(path, mode, *args, **kwargs)

    monkeypatch.setattr(Path, "open", concurrent_creator)
    with pytest.raises(FileExistsError):
        public_demo_seed.generate_seed(DESCRIPTOR, prepared_config, output)
    assert list(output.iterdir()) == []
    assert list(output.parent.iterdir()) == [output]


def test_failed_readback_never_publishes_archive(tmp_path, prepared_config, monkeypatch):
    output = tmp_path / "StarfallOffline/archive"
    original_read = Path.read_bytes

    def damaged_read(path):
        data = original_read(path)
        if path.name == "GetItemsRsp.pb":
            return data[:-1]
        return data

    monkeypatch.setattr(Path, "read_bytes", damaged_read)
    with pytest.raises(OSError, match=r"GetItemsRsp\.pb"):
        public_demo_seed.generate_seed(DESCRIPTOR, prepared_config, output)
    assert list(output.parent.iterdir()) == []


def test_existing_archive_link_is_preserved(tmp_path):
    output = tmp_path / "StarfallOffline/archive"
    output.parent.mkdir()
    missing_target = tmp_path / "absent"
    try:
        output.symlink_to(missing_target, target_is_directory=True)
    except OSError:
        if os.name != "nt":
            raise
        import _winapi

        missing_target.mkdir()
        _winapi.CreateJunction(str(missing_target), str(output))
        try:
            failed = run_seed(output, tmp_path)
            assert failed.returncode == 2 and "already exists" in failed.stderr
            assert output.is_junction() and output.resolve() == missing_target
        finally:
            output.rmdir()
    else:
        failed = run_seed(output, tmp_path)
        assert failed.returncode == 2 and "already exists" in failed.stderr
        assert output.is_symlink() and output.readlink() == missing_target and not missing_target.exists()


def run_archive_consumer(seed, prepared_config, assertions):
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
"""
    lua = os.environ.get("LUA54") or shutil.which("lua5.4") or shutil.which("lua54")
    assert lua, "set LUA54 to the Lua 5.4 executable"
    result = subprocess.run(
        [lua, "-", str(ROOT), str(prepared_config), str(seed)],
        cwd=ROOT, input=script.encode() + assertions + b'\nprint("PUBLIC_DEMO_ARCHIVE_OK")\n',
        capture_output=True, timeout=60,
    )
    assert result.returncode == 0, result.stderr.decode("utf-8", errors="replace")
    assert b"PUBLIC_DEMO_ARCHIVE_OK" in result.stdout


def test_real_archive_consumer_reads_generated_wire(seed, prepared_config):
    assertions = r"""
assert(archive.available and archive.active)
local profile, changed = archive:seed_profile({})
assert(changed and profile.actor.name == "本地演示档" and profile.actor.uin > 9007199254740992)
assert(math.type(profile.actor.uin) == "integer" and profile.actor.uin == 9007199254742201)
assert(profile.archiveImported and profile.archiveHomeImported and profile.archiveExtendedImported)
assert(profile.cardList[1].uin == profile.actor.uin and profile.cardList[1].cardUid > 9007199254740992)
assert(math.type(profile.cardList[1].cardUid) == "integer" and profile.cardList[1].cardUid == 9007199254743201)
assert(math.type(profile.cardList[2].cardUid) == "integer" and profile.cardList[2].cardUid == 9007199254743202)
assert(profile.cardList[2].uin == profile.actor.uin and profile.teams[1].uin == profile.actor.uin)
assert(profile.cardList[1].attributes[40000102] > 0 and profile.cardList[1].power > 0)
assert(profile.teams[1].cardIds[1] == profile.cardList[1].cardId)
assert(profile.items[1].uin == profile.actor.uin and profile.sceneInfos[2].sceneType == 2)
assert(profile.sceneInfos[1].curChapterInfo.stageOpenProgress == profile.chapters[50000101].stageOpenProgress)
profile.items[1].count = 42
profile.teams[1].cardIds[1] = profile.cardList[2].cardId
local _, reseeded = archive:seed_profile(profile)
assert(not reseeded and profile.items[1].count == 42 and profile.teams[1].cardIds[1] == profile.cardList[2].cardId)
"""
    run_archive_consumer(seed, prepared_config, assertions.encode())
