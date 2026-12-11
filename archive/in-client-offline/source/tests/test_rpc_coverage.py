import csv
import json
from pathlib import Path

import pytest

from tools.rpc_coverage import (
    build_coverage,
    build_request_rows,
    collect_call_sites,
    main,
    parse_proto_requests,
    write_coverage,
)

ROOT = Path(__file__).resolve().parents[1]

PROTO_SOURCE = """local Proto = {
  MsgIdByName = {
    DbQueryUniqueDataReq = 101,
    GetResVersionReq = 202,
    KickOffUserFromGameReq = 209,
    AuthTokenReq = 1001,
    EnterGameReq = 1002,
    EnterGameRsp = 1001002,
    ActivateHandBookGrowReq = 1145,
    ActivateHandBookGrowReq = 1420,
  },
  MsgNameByID = {
    [101] = "DbQueryUniqueDataReq",
    [202] = "GetResVersionReq",
    [209] = "KickOffUserFromGameReq",
    [1001] = "AuthTokenReq",
    [1002] = "EnterGameReq",
    [1001002] = "EnterGameRsp",
    [1145] = "ActivateHandBookGrowReq",
    [1420] = "ActivateHandBookGrowReq",
  },
  MsgName = {
    EnterGameReq = "EnterGameReq",
  },
}
"""


def test_build_coverage_marks_only_real_handlers():
    requests = [
        {"Request": "GetItemsReq", "MessageId": "1301", "CallSites": "1", "Files": "ActorService.lua"},
        {"Request": "ChallengeStageReq", "MessageId": "1503", "CallSites": "1", "Files": "BattleService.lua"},
        {"Request": "BuyGiftReq", "MessageId": "12002", "CallSites": "1", "Files": "ShopService.lua"},
    ]
    bootstrap = "handlers.GetItemsReq = function() end\nhandlers.EnterGameReq = function() end"
    battle = "battle.handlers.ChallengeStageReq = function() end"

    report = build_coverage(requests, bootstrap, battle)

    assert report["summary"] == {"total": 3, "implemented": 1, "partial": 1, "disabled": 0, "unimplemented": 1, "routed": 2}
    assert [entry["status"] for entry in report["entries"]] == [
        "implemented_local", "implemented_partial", "unimplemented"
    ]
    assert report["entries"][1]["handler"] == "OfflineBattle"
    assert report["entries"][2]["request"] == "BuyGiftReq"


def test_arena_coverage_requires_the_scoped_transport():
    bootstrap = (ROOT / "patches/lua/OfflineBootstrap.lua").read_text(encoding="utf-8")
    battle = (ROOT / "patches/lua/OfflineBattle.lua").read_text(encoding="utf-8")
    arena = (ROOT / "patches/lua/OfflineArena.lua").read_text(encoding="utf-8")
    operations = [
        ("ArenaGetAllReq", 10101), ("ArenaGetOpponentFormationReq", 10112),
        ("ArenaSetDefenseReq", 10106), ("ArenaGetRankRewardReq", 10116),
        ("GetOtherDetailInfoReq", 1113), ("PrepareBattleReq", 1901),
        ("ChallengeStageReq", 1503), ("GetBattleRecordReq", 1905),
    ]
    requests = [
        {"Request": name, "MessageId": str(message_id), "CallSites": "1", "Files": "OriginalService.lua"}
        for name, message_id in operations
    ]
    report = build_coverage(requests, bootstrap, battle, extra_handlers={"OfflineArena": arena})
    entries = {entry["request"]: entry for entry in report["entries"]}
    assert entries["ArenaGetAllReq"]["status"] == "implemented_partial"
    assert entries["ArenaSetDefenseReq"]["status"] == "implemented_partial"
    assert entries["ArenaGetRankRewardReq"]["status"] == "disabled_evidence"
    for name in ("ArenaGetOpponentFormationReq", "GetOtherDetailInfoReq", "GetBattleRecordReq"):
        assert entries[name]["handler"] == "OfflineArena"
        assert entries[name]["status"] == "implemented_partial"
    for name in ("PrepareBattleReq", "ChallengeStageReq"):
        assert entries[name]["handler"] == "OfflineBattle"
        assert "本地 NPC" in entries[name]["notes"]
    without_transport = bootstrap.replace("arenaTransport.handle(sendMsgName", "unwired(sendMsgName")
    report = build_coverage(requests, without_transport, battle, extra_handlers={"OfflineArena": arena})
    assert not any(row["handler"] == "OfflineArena" for row in report["entries"])


def test_write_coverage_emits_json(tmp_path):
    output = tmp_path / "coverage.json"
    report = {"summary": {"total": 0, "implemented": 0, "unimplemented": 0}, "entries": []}
    write_coverage(output, report)
    assert json.loads(output.read_text(encoding="utf-8")) == report


def test_csv_request_shape_is_preserved():
    row = {"Request": "GetItemsReq", "MessageId": "1301", "CallSites": "2", "Files": "A.lua;B.lua"}
    report = build_coverage([row], "", "")
    entry = report["entries"][0]
    assert entry["message_id"] == 1301
    assert entry["call_sites"] == 2
    assert entry["files"] == "A.lua;B.lua"


def test_parse_proto_requests_filters_client_requests():
    requests = parse_proto_requests(PROTO_SOURCE)
    assert requests == {
        "AuthTokenReq": 1001,
        "EnterGameReq": 1002,
        "ActivateHandBookGrowReq": 1420,
    }


def test_parse_proto_requests_rejects_inconsistent_name_table():
    broken = PROTO_SOURCE.replace('[1002] = "EnterGameReq"', '[1002] = "SomethingElseReq"')
    with pytest.raises(ValueError, match="EnterGameReq"):
        parse_proto_requests(broken)


def test_collect_call_sites_counts_only_literal_net_send(tmp_path):
    (tmp_path / "ActorService.lua").write_text(
        "Net.Send(Proto.MsgName.GetItemsReq, msg)\n"
        "Net.Send( Proto.MsgName.GetItemsReq , msg)\n"
        "if sendMsgName == Proto.MsgName.GetItemsReq then end\n",
        encoding="utf-8",
    )
    (tmp_path / "BattleService.lua").write_text(
        "Net.Send(\n    Proto.MsgName.ChallengeStageReq, msg, cb)\n"
        "Net.Send(sendMsgName, msg)\n",
        encoding="utf-8",
    )
    (tmp_path / "notes.txt").write_text(
        "Net.Send(Proto.MsgName.FakeReq, msg)", encoding="utf-8"
    )

    sites = collect_call_sites(tmp_path)

    assert sites == {
        "GetItemsReq": {"call_sites": 2, "files": ["ActorService.lua"]},
        "ChallengeStageReq": {"call_sites": 1, "files": ["BattleService.lua"]},
    }


def test_build_request_rows_merges_calls_with_proto_ids():
    proto = {"GetItemsReq": 1301, "ChallengeStageReq": 1503, "OfflineReq": 1104}
    sites = {
        "GetItemsReq": {"call_sites": 2, "files": ["B.lua", "A.lua"]},
        "ChallengeStageReq": {"call_sites": 1, "files": ["C.lua"]},
    }

    rows = build_request_rows(proto, sites)

    assert rows == [
        {"Request": "ChallengeStageReq", "MessageId": "1503", "CallSites": "1", "Files": "C.lua"},
        {"Request": "GetItemsReq", "MessageId": "1301", "CallSites": "2", "Files": "A.lua; B.lua"},
    ]


def test_build_request_rows_rejects_calls_missing_from_proto():
    with pytest.raises(ValueError, match="GhostReq"):
        build_request_rows({}, {"GhostReq": {"call_sites": 1, "files": ["X.lua"]}})


def test_build_coverage_respects_battle_merge_exclusion():
    bootstrap = (
        "handlers.GetSceneInfoReq = function() end\n"
        "for name, handler in pairs(battle.handlers) do\n"
        '  if name ~= "GetSceneInfoReq" then\n'
        "    handlers[name] = handler\n"
        "  end\n"
        "end\n"
    )
    battle = (
        "battle.handlers.GetSceneInfoReq = function() end\n"
        "battle.handlers.ChallengeStageReq = function() end\n"
    )
    rows = [
        {"Request": "GetSceneInfoReq", "MessageId": "1501", "CallSites": "3", "Files": "A.lua"},
        {"Request": "ChallengeStageReq", "MessageId": "1503", "CallSites": "1", "Files": "B.lua"},
    ]

    report = build_coverage(rows, bootstrap, battle)

    assert report["entries"][0]["handler"] == "OfflineBootstrap"
    assert report["entries"][1]["handler"] == "OfflineBattle"
    assert report["handler_conflicts"] == [
        {
            "request": "GetSceneInfoReq",
            "handlers": ["OfflineBootstrap", "OfflineBattle"],
            "effective": "OfflineBootstrap",
        }
    ]


def test_build_coverage_separates_protocol_only_requests():
    rows = [{"Request": "GetItemsReq", "MessageId": "1301", "CallSites": "1", "Files": "A.lua"}]
    bootstrap = (
        "handlers.GetItemsReq = function() end\n"
        "handlers.OfflineReq = function() end\n"
    )
    proto = {"GetItemsReq": 1301, "OfflineReq": 1104, "BuyGiftReq": 12002}

    report = build_coverage(rows, bootstrap, "", protocol_requests=proto)

    assert report["summary"] == {"total": 1, "implemented": 1, "partial": 0, "disabled": 0, "unimplemented": 0, "routed": 1}
    assert report["entries"][0]["called_by_client"] is True
    assert report["protocol"] == {
        "defined": 3,
        "called": 1,
        "uncalled": 2,
        "uncalled_implemented": 1,
    }
    assert report["protocol_only"] == [
        {
            "request": "BuyGiftReq",
            "message_id": 12002,
            "call_sites": 0,
            "files": "",
            "called_by_client": False,
            "status": "not_called_by_client",
            "handler": None,
        },
        {
            "request": "OfflineReq",
            "message_id": 1104,
            "call_sites": 0,
            "files": "",
            "called_by_client": False,
            "status": "implemented_local",
            "handler": "OfflineBootstrap",
        },
    ]


def test_main_reads_legacy_csv(tmp_path):
    csv_path = tmp_path / "requests.csv"
    with csv_path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=["Request", "MessageId", "CallSites", "Files"])
        writer.writeheader()
        writer.writerow(
            {"Request": "GetItemsReq", "MessageId": "1301", "CallSites": "1", "Files": "ActorService.lua"}
        )
    bootstrap = tmp_path / "OfflineBootstrap.lua"
    bootstrap.write_text("handlers.GetItemsReq = function() end\n", encoding="utf-8")
    battle = tmp_path / "OfflineBattle.lua"
    battle.write_text("", encoding="utf-8")
    output = tmp_path / "rpc-coverage.json"

    assert main([
        "--requests", str(csv_path),
        "--bootstrap", str(bootstrap),
        "--battle", str(battle),
        "--output", str(output),
    ]) == 0

    report = json.loads(output.read_text(encoding="utf-8"))
    assert report["summary"] == {"total": 1, "implemented": 1, "partial": 0, "disabled": 0, "unimplemented": 0, "routed": 1}
    assert "protocol" not in report


def test_main_scans_proto_and_game_source(tmp_path):
    proto = tmp_path / "Proto.lua"
    proto.write_text(PROTO_SOURCE, encoding="utf-8")
    source = tmp_path / "game-source"
    source.mkdir()
    (source / "LoginService.lua").write_text(
        "Net.Send(Proto.MsgName.EnterGameReq, msg)\n"
        "Net.Send(Proto.MsgName.AuthTokenReq, msg)\n",
        encoding="utf-8",
    )
    bootstrap = tmp_path / "OfflineBootstrap.lua"
    bootstrap.write_text("handlers.EnterGameReq = function() end\n", encoding="utf-8")
    battle = tmp_path / "OfflineBattle.lua"
    battle.write_text("", encoding="utf-8")
    team = tmp_path / "OfflineTeam.lua"
    team.write_text("team.handlers.AuthTokenReq = function() end\n", encoding="utf-8")
    output = tmp_path / "rpc-coverage.json"

    assert main([
        "--proto", str(proto),
        "--game-source", str(source),
        "--bootstrap", str(bootstrap),
        "--battle", str(battle),
        "--module", "OfflineTeam=" + str(team),
        "--output", str(output),
    ]) == 0

    report = json.loads(output.read_text(encoding="utf-8"))
    assert report["summary"] == {"total": 2, "implemented": 2, "partial": 0, "disabled": 0, "unimplemented": 0, "routed": 2}
    assert report["entries"][0]["handler"] == "OfflineTeam"
    assert report["protocol"]["defined"] == 3
    assert [entry["request"] for entry in report["entries"]] == ["AuthTokenReq", "EnterGameReq"]
    assert [entry["request"] for entry in report["protocol_only"]] == ["ActivateHandBookGrowReq"]


def test_main_requires_a_request_source(tmp_path):
    with pytest.raises(SystemExit):
        main([
            "--bootstrap", str(tmp_path / "b.lua"),
            "--battle", str(tmp_path / "t.lua"),
            "--output", str(tmp_path / "o.json"),
        ])


def test_actor_module_counts_only_when_bootstrap_merges_its_handlers():
    requests = [{"Request": "SaveSettingsReq", "MessageId": "1116", "CallSites": "1", "Files": "ActorService.lua"}]
    module = {"OfflineActor": "actor.handlers.SaveSettingsReq = function() end"}
    bootstrap = 'local actor = require("OfflineActor").new(profileStore, transactionSession)\n'
    assert build_coverage(requests, bootstrap, "", extra_handlers=module)["summary"]["implemented"] == 0

    bootstrap += "for name, handler in pairs(actor.handlers) do\n  handlers[name] = handler\nend\n"
    report = build_coverage(requests, bootstrap, "", extra_handlers=module)
    assert report["entries"][0]["handler"] == "OfflineActor"


def test_seal_routes_only_count_when_merged_and_pending_routes_are_partial():
    requests = [
        {"Request": "WearSealReq", "MessageId": "2402", "CallSites": "1", "Files": "SealService.lua"},
        {"Request": "CompositeSealReq", "MessageId": "2404", "CallSites": "1", "Files": "SealService.lua"},
    ]
    module = {"OfflineSeals": "seals.handlers.WearSealReq = wear\nseals.handlers.CompositeSealReq = composite"}
    bootstrap = 'local seals = require("OfflineSeals").new(profileStore, transactionSession)\n'
    assert build_coverage(requests, bootstrap, "", extra_handlers=module)["summary"]["unimplemented"] == 2

    bootstrap += "for name, handler in pairs(seals.handlers) do\n  handlers[name] = handler\nend\n"
    report = build_coverage(requests, bootstrap, "", extra_handlers=module)
    assert report["summary"] == {"total": 2, "implemented": 1, "partial": 1, "disabled": 0, "unimplemented": 0, "routed": 2}
    assert [row["status"] for row in report["entries"]] == ["implemented_local", "implemented_partial"]


def test_music_preference_handlers_are_registered_and_partial():
    requests = [
        {"Request": "OperateStarSoundReq", "MessageId": "1138", "CallSites": "1", "Files": "MusicPlaybackService.lua"},
        {"Request": "OperateSoundPlayListReq", "MessageId": "1139", "CallSites": "1", "Files": "MusicPlaybackService.lua"},
    ]
    module = {"OfflineMusicPreferences": (
        "music.handlers.OperateStarSoundReq = star\nmusic.handlers.OperateSoundPlayListReq = playlist"
    )}
    bootstrap = 'local music = require("OfflineMusicPreferences").new(profileStore, archive, session, slot)\n'
    assert build_coverage(requests, bootstrap, "", extra_handlers=module)["summary"]["unimplemented"] == 2
    bootstrap += "for name, handler in pairs(music.handlers) do\n  handlers[name] = handler\nend\n"
    entries = build_coverage(requests, bootstrap, "", extra_handlers=module)["entries"]
    assert [row["status"] for row in entries] == ["implemented_partial", "implemented_partial"]
    assert "插入" in entries[0]["notes"]
    assert "移动" in entries[1]["notes"]


def test_real_sources_generate_current_ledger():
    game_source = ROOT / "outputs" / "game-source-134405"
    proto_requests = parse_proto_requests((game_source / "Proto.lua").read_text(encoding="utf-8"))
    rows = build_request_rows(proto_requests, collect_call_sites(game_source))

    report = build_coverage(
        rows,
        (ROOT / "patches" / "lua" / "OfflineBootstrap.lua").read_text(encoding="utf-8"),
        (ROOT / "patches" / "lua" / "OfflineBattle.lua").read_text(encoding="utf-8"),
        protocol_requests=proto_requests,
        extra_handlers={
            name: (ROOT / "patches" / "lua" / f"{name}.lua").read_text(encoding="utf-8")
            for name in ("OfflineTeam", "OfflineGrowth", "OfflineEnergy", "OfflineShop", "OfflinePurchase", "OfflineBenefits", "OfflineTasks", "OfflineBadges", "OfflineGacha", "OfflineSupplies", "OfflineGuild", "OfflineExpedition", "OfflineExploration", "OfflineDispatch", "OfflineMail", "OfflineFrost", "OfflineActor", "OfflineSeals", "OfflineBag", "OfflineChapterRewards", "OfflineCardCollection", "OfflineHistoricalMiniGame", "OfflineMusicPreferences", "OfflineHistoricalMarket")
        },
    )

    assert {entry["request"]: entry["status"] for entry in report["entries"] if entry["handler"] == "OfflineBadges"} == {
        "LevelupBadgeReq": "implemented_partial", "SetBadgeLockStateReq": "implemented_local",
        "TakeoffBadgeReq": "implemented_local", "WearBadgeReq": "implemented_local",
    }
    assert {entry["request"]: entry["status"] for entry in report["entries"] if entry["handler"] == "OfflineBag"} == {
        "UseItemReq": "implemented_partial", "BatchUseItemsReq": "implemented_local", "SaleItemReq": "disabled_evidence",
    }
    gacha = {entry["request"]: entry for entry in report["entries"]
             if entry["request"] in ("DoGachaReq", "GetGachaInfoReq", "GetGachaRecordsReq")}
    assert {name: (row["status"], row["handler"]) for name, row in gacha.items()} == {
        "DoGachaReq": ("implemented_partial", "OfflineGacha"),
        "GetGachaInfoReq": ("implemented_local", "OfflineBootstrap"),
        "GetGachaRecordsReq": ("implemented_local", "OfflineGacha"),
    }
    assert all(term in gacha["DoGachaReq"]["notes"] for term in ("暂挂", "回执"))
    collection = {entry["request"]: entry for entry in report["entries"] if entry["handler"] == "OfflineCardCollection"}
    assert {request: entry["status"] for request, entry in collection.items()} == {
        "ActivateHandBookGrowReq": "implemented_partial",
        "FetchHandBookRewardReq": "implemented_partial",
        "SetCardFocusReq": "implemented_local",
        "ClickCardStoryEventReportReq": "implemented_partial",
    }
    for request in ("ActivateHandBookGrowReq", "FetchHandBookRewardReq", "ClickCardStoryEventReportReq"):
        assert "暂挂" in collection[request]["notes"]
    expedition = {entry["request"]: entry for entry in report["entries"] if entry["handler"] == "OfflineExpedition"}
    assert {request: entry["status"] for request, entry in expedition.items()} == {
        "GetExpeditionInfoReq": "disabled_evidence",
        "GetExpeditionRewardReq": "disabled_evidence",
    }
    assert "原服归档" in expedition["GetExpeditionInfoReq"]["notes"]
    assert "奖品" in expedition["GetExpeditionRewardReq"]["notes"]
    history = {entry["request"]: entry for entry in report["entries"] if entry["handler"] == "OfflineHistoricalMiniGame"}
    assert {name: entry["status"] for name, entry in history.items()} == {
        "ActivityGetMiniGameReq": "implemented_partial",
        "ActivityPlayMiniGameReq": "implemented_partial",
        "ActivityRewardMiniGameReq": "implemented_partial",
        "ActivityStageTaskRewardReq": "implemented_partial",
    }
    assert "第三局" in history["ActivityPlayMiniGameReq"]["notes"]
    assert all(term in history["ActivityPlayMiniGameReq"]["notes"] for term in ("花田采撷", "首局", "2000"))
    assert "条件 267" in history["ActivityStageTaskRewardReq"]["notes"]
    exchange = {entry["request"]: entry for entry in report["entries"] if entry["message_id"] in (10803, 10815, 10823)}
    market = exchange["ActivityStageShopBuyReq"]
    assert market["status"] == "implemented_partial" and market["handler"] == "OfflineHistoricalMarket"
    assert all(term in market["notes"] for term in ("12 格", "本地历史", "不限量"))
    assert all(row["status"] == "unimplemented" for row in exchange.values() if row != market)
    music = {entry["request"]: entry for entry in report["entries"] if entry["handler"] == "OfflineMusicPreferences"}
    assert {name: entry["status"] for name, entry in music.items()} == {
        "OperateStarSoundReq": "implemented_partial", "OperateSoundPlayListReq": "implemented_partial",
    }
    assert "插入" in music["OperateStarSoundReq"]["notes"]
    assert "移动" in music["OperateSoundPlayListReq"]["notes"]
    assert report["summary"] == {"total": 296, "implemented": 103, "partial": 21, "disabled": 3, "unimplemented": 169, "routed": 127}
    assert report["protocol"] == {
        "defined": 325,
        "called": 296,
        "uncalled": 29,
        "uncalled_implemented": 1,
    }
    battle = {entry["request"]: entry for entry in report["entries"] if entry["handler"] == "OfflineBattle"}
    assert {request: entry["status"] for request, entry in battle.items()} == {
        "ChallengeStageReq": "implemented_partial",
        "FinishPlotReq": "implemented_local",
        "GetStagePrepareInfoReq": "implemented_partial",
        "PrepareBattleReq": "implemented_partial",
        "SaveStagePrepareInfoReq": "implemented_local",
    }
    for request in ("ChallengeStageReq", "PrepareBattleReq"):
        notes = battle[request]["notes"]
        assert all(term in notes for term in ("50110102", "drop_reward", "drop_reward_activity",
                                             "22030101", "22130101", "场景 6"))
    assert "场景 6" in battle["GetStagePrepareInfoReq"]["notes"]
    scene = next(entry for entry in report["entries"] if entry["request"] == "GetSceneInfoReq")
    assert scene["handler"] == "OfflineBootstrap"
    assert [entry["request"] for entry in report["entries"] if entry["handler"] == "OfflineActor"] == [
        "ChangeFaceReq", "ChangeHeadReq", "ChangeNameReq", "FinishGuideReq", "SaveSettingsReq",
        "SetBirthdayReq", "SetCardFashionShowReq", "SetProfileDisplayCardsReq", "SetProfileShowResourceReq", "SyncItemsReq",
    ]
    assert {entry["request"]: entry["status"] for entry in report["entries"] if entry["handler"] == "OfflineSeals"} == {
        "GetSealWearInfoReq": "implemented_local", "WearSealReq": "implemented_local", "TakeoffSealReq": "implemented_local",
        "CompositeSealReq": "implemented_partial", "SealBigAddUpReq": "implemented_partial",
        "SealBigLevelupReq": "implemented_partial", "SealBigQualityUpReq": "implemented_partial",
    }
    assert report["handler_conflicts"] == [
        {
            "request": "GetEnergyRecoverInfoReq",
            "handlers": ["OfflineBootstrap", "OfflineEnergy"],
            "effective": "OfflineEnergy",
        },
        {
            "request": "GetGachaRecordsReq",
            "handlers": ["OfflineBootstrap", "OfflineGacha"],
            "effective": "OfflineGacha",
        },
        {
            "request": "GetGiftInfoReq",
            "handlers": ["OfflineBootstrap", "OfflineBenefits"],
            "effective": "OfflineBenefits",
        },
        {
            "request": "GetPurchaseProductsReq",
            "handlers": ["OfflineBootstrap", "OfflineBenefits", "OfflinePurchase"],
            "effective": "OfflineBenefits",
        },
        {
            "request": "GetSceneInfoReq",
            "handlers": ["OfflineBootstrap", "OfflineBattle"],
            "effective": "OfflineBootstrap",
        },
        {
            "request": "PurchaseBuyReq",
            "handlers": ["OfflineBenefits", "OfflinePurchase"],
            "effective": "OfflineBenefits",
        },
        {
            "request": "PurchaseGetReq",
            "handlers": ["OfflineBootstrap", "OfflineBenefits", "OfflinePurchase"],
            "effective": "OfflineBenefits",
        },
    ]
    offline = next(entry for entry in report["protocol_only"] if entry["request"] == "OfflineReq")
    assert offline["status"] == "implemented_local"


def test_bag_coverage_records_supported_partial_and_evidence_disabled():
    requests = [
        {"Request": name, "MessageId": str(number), "CallSites": "1", "Files": "BagService.lua"}
        for name, number in [("UseItemReq", 1304), ("BatchUseItemsReq", 1311), ("SaleItemReq", 1305)]
    ]
    source = "\n".join(f"bag.handlers.{r['Request']} = function() end" for r in requests)
    bootstrap = 'local bag = require("OfflineBag").new(store, 1)\nfor name, handler in pairs(bag.handlers) do\n handlers[name] = handler\nend'
    report = build_coverage(requests, bootstrap, "", extra_handlers={"OfflineBag": source})
    assert [r["status"] for r in report["entries"]] == ["implemented_partial", "implemented_local", "disabled_evidence"]
    assert report["summary"] == {"total": 3, "implemented": 1, "partial": 1, "disabled": 1, "unimplemented": 0, "routed": 3}
    unregistered = build_coverage(requests, "", "", extra_handlers={"OfflineBag": source})
    assert unregistered["summary"]["unimplemented"] == 3


def test_mainline_chapter_reward_is_partial_only_when_bootstrap_registers_it():
    requests = [{"Request": "FetchSceneChapterRewardReq", "MessageId": "1506",
                 "CallSites": "1", "Files": "AdventureService.lua"}]
    source = {"OfflineChapterRewards": "chapterRewards.handlers.FetchSceneChapterRewardReq = function() end"}
    constructor = 'local chapterRewards = require("OfflineChapterRewards").new(store, 1)\n'
    unregistered = build_coverage(requests, constructor, "", extra_handlers=source)
    assert unregistered["entries"][0]["status"] == "unimplemented"

    registration = "for name, handler in pairs(chapterRewards.handlers) do\n  handlers[name] = handler\nend\n"
    report = build_coverage(requests, constructor + registration, "", extra_handlers=source)
    assert report["entries"][0]["status"] == "implemented_partial"
    assert report["entries"][0]["handler"] == "OfflineChapterRewards"
