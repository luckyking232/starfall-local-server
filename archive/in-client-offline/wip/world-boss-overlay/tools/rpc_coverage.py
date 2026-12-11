"""生成《星落》本地 RPC 覆盖台账。

请求清单来自客户端事实，而非手工维护的 CSV：
- outputs/game-source-134405/Proto.lua 的 MsgIdByName/MsgNameByID 给出协议定义的
  请求（*Req 且消息号 >= 1000，重复键按 Lua 语义后者覆盖前者）；
- 客户端 lua 源码中的 Net.Send(Proto.MsgName.XxxReq, ...) 字面调用点给出
  原客户端真实会发出的请求，只有这些请求才计入“必须实现”；
- patches/lua/OfflineBootstrap.lua 与 OfflineBattle.lua 中的 handlers.XxxReq
  赋值给出本地实现。OfflineBootstrap 会把 battle.handlers 合并进统一分发表
  （合并时显式跳过的名字以 bootstrap 自己的 handler 为准），覆盖状态按合并后
  的实际分发计算。其他独立模块通过 --module NAME=PATH 加入，扫描其
  module.handlers.XxxReq 赋值并记录模块名与分发冲突。

`routed` 统计分发表中有处理器的真实客户端请求。已有路由沿用原台账口径，
已知存在暂挂分支的请求单计为 `partial`，有证据而明确禁用的请求单计为 `disabled`。
"""

from __future__ import annotations

import argparse
import csv
import json
import re
from pathlib import Path

BOOTSTRAP_HANDLER = re.compile(r"(?<!\.)\bhandlers\.([A-Za-z0-9_]+)\s*=")
BATTLE_HANDLER = re.compile(r"\bbattle\.handlers\.([A-Za-z0-9_]+)\s*=")
BATTLE_MERGE = re.compile(
    r"for\s+name\s*,\s*handler\s+in\s+pairs\(battle\.handlers\)\s+do(.*?)\n\s*end",
    re.S,
)
BATTLE_MERGE_EXCLUSION = re.compile(r'\bname\s*~=\s*"([A-Za-z0-9_]+)"')
NET_SEND = re.compile(r"Net\.Send\(\s*Proto\.MsgName\.([A-Za-z0-9_]+)")
PROTO_NAME_ID = re.compile(r"([A-Za-z0-9_]+)\s*=\s*(\d+)")
PROTO_ID_NAME = re.compile(r'\[(\d+)\]\s*=\s*"([A-Za-z0-9_]+)"')
REQUEST_MIN_MESSAGE_ID = 1000


def _table_body(source: str, table: str) -> str:
    match = re.search(r"\b" + table + r"\s*=\s*\{(.*?)\n\s*\}", source, re.S)
    if not match:
        raise ValueError(f"Proto.lua 中未找到表 {table}")
    return match.group(1)


def parse_proto_requests(proto_source: str) -> dict[str, int]:
    """解析 Proto.lua，返回协议定义的客户端请求（名字 -> 消息号）。

    只收 *Req 且消息号 >= 1000 的条目；MsgIdByName 中的重复键按 Lua 语义
    后者覆盖前者。解析结果与 MsgNameByID 交叉校验，不一致时报错。
    """
    id_by_name: dict[str, int] = {}
    for name, message_id in PROTO_NAME_ID.findall(_table_body(proto_source, "MsgIdByName")):
        id_by_name[name] = int(message_id)
    name_by_id: dict[int, str] = {}
    for message_id, name in PROTO_ID_NAME.findall(_table_body(proto_source, "MsgNameByID")):
        name_by_id[int(message_id)] = name
    requests = {
        name: message_id
        for name, message_id in id_by_name.items()
        if name.endswith("Req") and message_id >= REQUEST_MIN_MESSAGE_ID
    }
    mismatched = [
        f"{name}={message_id}"
        for name, message_id in sorted(requests.items())
        if name_by_id.get(message_id) != name
    ]
    if mismatched:
        raise ValueError(
            "Proto.lua 的 MsgIdByName 与 MsgNameByID 不一致：" + ", ".join(mismatched)
        )
    return requests


def collect_call_sites(source_dir: Path) -> dict[str, dict]:
    """扫描目录下所有 .lua，统计 Net.Send(Proto.MsgName.Xxx, ...) 字面调用点。"""
    sites: dict[str, dict] = {}
    for path in sorted(source_dir.rglob("*.lua")):
        text = path.read_text(encoding="utf-8", errors="replace")
        for name in NET_SEND.findall(text):
            site = sites.setdefault(name, {"call_sites": 0, "files": set()})
            site["call_sites"] += 1
            site["files"].add(path.name)
    return {
        name: {"call_sites": site["call_sites"], "files": sorted(site["files"])}
        for name, site in sites.items()
    }


def build_request_rows(proto_requests: dict[str, int], call_sites: dict[str, dict]) -> list[dict]:
    """合并协议定义与调用点，生成台账行；只纳入客户端实际调用的请求。"""
    unknown = sorted(name for name in call_sites if name not in proto_requests)
    if unknown:
        raise ValueError("调用点引用了 Proto.lua 未定义的请求：" + ", ".join(unknown))
    return [
        {
            "Request": name,
            "MessageId": str(proto_requests[name]),
            "CallSites": str(call_sites[name]["call_sites"]),
            "Files": "; ".join(sorted(call_sites[name]["files"])),
        }
        for name in sorted(call_sites)
    ]


MODULE_HANDLER = re.compile(r"\b[A-Za-z_][A-Za-z0-9_]*\.handlers\.([A-Za-z0-9_]+)\s*=")
REGISTERED_MODULES = ("OfflineActor", "OfflineSeals", "OfflineBag", "OfflineChapterRewards",
                      "OfflineBadges", "OfflineCardCollection", "OfflineExpedition", "OfflineHistoricalMiniGame",
                      "OfflineMusicPreferences", "OfflineHistoricalMarket", "OfflineArena", "OfflineWorldBoss")
PARTIAL_SEAL_REQUESTS = {"CompositeSealReq", "SealBigLevelupReq", "SealBigQualityUpReq", "SealBigAddUpReq"}
CARD_COLLECTION_BOUNDARIES = {
    "ActivateHandBookGrowReq": "按配置单步激活；编号 0 代表全部激活，跨组及末尾规则待核对，整笔暂挂。",
    "FetchHandBookRewardReq": "普通已持有未领成员全领；混有隐藏、未开放或奖项缺证成员时整笔暂挂。",
    "ClickCardStoryEventReportReq": "记录原配置可达的时装、故事和语音；未持有的衣装预览及缺证组合整批暂挂。",
}
BATTLE_DROP_BOUNDARY = (
    "保留无掉落组的主线战斗（如 50110102）及独立场景处理。"
    "通用关卡引用 drop_reward 或 drop_reward_activity 时暂挂新备战和结算，"
    "例如 50130101 的 22030101／22130101 分配表缺证。"
)
EXPEDITION_BATTLE_BOUNDARY = "场景 6 缺原章关、波次及结算依据，暂挂且不回放旧实验。"
BATTLE_BOUNDARIES = {
    "GetStagePrepareInfoReq": "通用编队继续可读。场景 6 缺原关卡和波次配置，暂挂。",
    "PrepareBattleReq": BATTLE_DROP_BOUNDARY + EXPEDITION_BATTLE_BOUNDARY,
    "ChallengeStageReq": BATTLE_DROP_BOUNDARY + EXPEDITION_BATTLE_BOUNDARY,
}
EXPEDITION_BOUNDARIES = {
    "GetExpeditionInfoReq": "缺原服归档及原章关、轮换配置，暂挂信息查询。",
    "GetExpeditionRewardReq": "原奖励表只有名称和星数门槛，缺奖品内容，暂挂领奖。",
}
MINIGAME_BOUNDARIES = {
    "ActivityGetMiniGameReq": "仅提供本地历史第 1 期花田采撷、第 2 期丰盈仓廪的成绩与任务读取。",
    "ActivityPlayMiniGameReq": "花田采撷仅首局正分自然结束且日累计低于 2000，丰盈仓廪仅前两次正分自然局。"
    "花田采撷第二局起、丰盈仓廪第三局起、零分、提前退出及跨日规则暂挂。",
    "ActivityRewardMiniGameReq": "仅接入第 1、2 期本地历史已达成的原日奖，跨日规则暂挂。",
    "ActivityStageTaskRewardReq": "仅匹配第 1、2 期条件 267 的本地任务 UID 和原任务按钮，其余活动任务未接入。",
}
MARKET_BOUNDARY = (
    "仅第 2 期本地历史丰收市集的原购买确认可兑换 12 格有限永久物品。"
    "头像框、背景道具、音乐授权及三格不限量计数暂挂。"
)
MUSIC_BOUNDARIES = {
    "OperateStarSoundReq": "可收藏空列表的首首可见曲目、取消既有收藏。非空列表插入位置缺证，暂挂。",
    "OperateSoundPlayListReq": "空列表可加入默认曲 70160002，移除后须保留至少一首。其他首曲、插入与移动规则暂挂。",
}
ARENA_BOUNDARIES = {
    "ArenaGetAllReq": "原存档竞技快照可读。原窗口的本地 NPC 对练名单单独投影，正式次数与排位暂挂。",
    "ArenaGetMatchReq": "本地 NPC 对练仅刷新固定名单，原匹配与轮换规则暂挂。",
    "ArenaGetOpponentFormationReq": "从已选择的本地 NPC 读取同版固定练习阵容，原排行换位分支暂挂。",
    "GetStagePrepareInfoReq": "场景 5 使用隔离的本地 NPC 对练布阵槽。",
    "SaveStagePrepareInfoReq": "场景 5 保存已核的本地 NPC 对练攻击布阵。",
    "PrepareBattleReq": "场景 5 只冻结玩家本次确认的本地 NPC 对练备战。",
    "ChallengeStageReq": "场景 5 在原等待器下分帧计算本地 NPC 对练，提交真实战报，原排位结算暂挂。",
    "ArenaGetAllDefenseReq": "读取本地竞技防守类型 0。好友类型 1 沿原有处理。",
    "ArenaSetDefenseReq": "写入本地竞技防守类型 0。好友类型 1 沿原有处理。",
    "ArenaGetTopRankReq": "仅投影本地 NPC 名单，原竞技榜及荣誉暂挂。",
    "GetOtherDetailInfoReq": "仅接入本地 NPC 的原人物窗口只读资料。",
    "GetOtherCardInfoReq": "仅接入本地 NPC 与相符卡牌的原详情。",
    "ArenaGetRecordReq": "列出当前槽已提交的本地 NPC 对练战绩。",
    "GetBattleRecordReq": "在本地战绩页恢复同一条已提交的完整原 PvP 战报。",
}
ARENA_DISABLED = {
    "ArenaRefreshFightCDReq": "原下次开战时间和清冷却实际扣费待核对。",
    "ArenaResetFightNumReq": "原购买、补量、扣减时机与费用待核对。",
    "ArenaGetRankRewardReq": "原赛季阶段、排名资格和实际发奖待核对，只显示原奖励表。",
}
WORLD_BOSS_BOUNDARIES = {
    "GetWorldBossScheduleReq": "读取所选冻结期次的本地赛程投影。原运营排期待核对。",
    "GetWorldBossAllInfoReq": "读取本槽当前期真实单场最高伤害及当时阵容。每日资格、已领和日切待核对。",
    "GetWorldBossRankReq": "按原零起始分页读取本槽唯一真实成绩。真实排名、分位和并列规则待核对。",
    "GetFeatureScheduleReq": "附加与 3002 同源的世界 BOSS 本地期次和成绩，保留已有霜冻日程。",
    "GetStagePrepareInfoReq": "场景 34 读取所选期次对应原关卡的独立布阵槽。",
    "SaveStagePrepareInfoReq": "场景 34 验证并保存原攻击布阵。",
    "PrepareBattleReq": "场景 34 用所选冻结配置和真实自有阵容启动原实时战斗。",
    "ChallengeStageReq": "场景 34 按原战报总伤害保存本地战报和最高成绩。退出资格及运营奖励待核对。",
}
WORLD_BOSS_DISABLED = {
    "FetchWorldBossDailyRewardReq": "前 3 次奖励的原资格、跨日和 3003 分档待核对。请求明确拒绝且零写。",
}


def _module_handlers_registered(bootstrap_source: str, module: str) -> bool:
    if module == "OfflineArena":
        return bool(
            re.search(r'local arena = require\("OfflineArena"\)\.new\(', bootstrap_source)
            and re.search(r'local arenaTransport = require\("OfflineArenaTransport"\)\.new\(', bootstrap_source)
            and re.search(
                r"if arenaRequest then\s+arenaTransport\.handle\(sendMsgName, msg, head, \w+\)"
                r"\s+return\s+end\s+queueResponse\(sendMsgName",
                bootstrap_source,
            )
        )
    if module == "OfflineWorldBoss":
        return bool(
            re.search(r'local WorldBoss = require\("OfflineWorldBoss"\)', bootstrap_source)
            and re.search(r"local boss = WorldBoss\.new\(", bootstrap_source)
            and re.search(r"worldBossTransport = \{handles = handles, handle = handle\}", bootstrap_source)
            and re.search(
                r"if worldBossRequest then\s+worldBossTransport\.handle\(sendMsgName, msg, head, \w+\)\s+return",
                bootstrap_source,
            )
        )
    # The two historical scopes share one handler factory. Bootstrap registers Mini2's
    # handlers as the default refusal path and chooses the instance for scoped requests.
    if module == "OfflineHistoricalMiniGame":
        module = "OfflineHistoricalMini2"
    constructor = re.search(
        rf'(?m)^\s*local\s+(\w+)\s*=\s*require\("{re.escape(module)}"\)(?:\.new\(|[ \t]*$)',
        bootstrap_source,
    )
    if constructor is None:
        return False
    variable = re.escape(constructor[1])
    return re.search(
        rf"for\s+name\s*,\s*handler\s+in\s+pairs\({variable}\.handlers\)\s+do"
        r"\s+handlers\[name\]\s*=\s*handler\s+end\b",
        bootstrap_source,
    ) is not None


def _effective_handlers(
    bootstrap_source: str,
    battle_source: str,
    extra_handlers: dict[str, str] | None = None,
) -> dict[str, str]:
    """按 OfflineBootstrap 的合并逻辑计算每个请求实际生效的 handler 所在模块。"""
    bootstrap_handlers = set(BOOTSTRAP_HANDLER.findall(bootstrap_source))
    battle_handlers = set(BATTLE_HANDLER.findall(battle_source))
    merged_elsewhere: set[str] = set()
    for merge_body in BATTLE_MERGE.findall(bootstrap_source):
        merged_elsewhere.update(BATTLE_MERGE_EXCLUSION.findall(merge_body))
    effective = {name: "OfflineBootstrap" for name in bootstrap_handlers}
    for name in sorted(battle_handlers):
        if name not in merged_elsewhere:
            effective.setdefault(name, "OfflineBattle")
    for module, source in (extra_handlers or {}).items():
        if module in {"OfflineArena", "OfflineWorldBoss"}:
            continue
        for name in MODULE_HANDLER.findall(source):
            effective[name] = module
    if "OfflineArena" in (extra_handlers or {}):
        for name in (*ARENA_BOUNDARIES, *ARENA_DISABLED):
            effective.setdefault(name, "OfflineArena")
    if "OfflineWorldBoss" in (extra_handlers or {}):
        for name in (*WORLD_BOSS_BOUNDARIES, *WORLD_BOSS_DISABLED):
            effective.setdefault(name, "OfflineWorldBoss")
    return effective


def build_coverage(
    requests,
    bootstrap_source: str,
    battle_source: str,
    protocol_requests: dict[str, int] | None = None,
    extra_handlers: dict[str, str] | None = None,
) -> dict:
    extra_handlers = {
        name: source
        for name, source in (extra_handlers or {}).items()
        if name not in REGISTERED_MODULES or _module_handlers_registered(bootstrap_source, name)
    }
    effective = _effective_handlers(bootstrap_source, battle_source, extra_handlers)
    handler_sets = {
        "OfflineBootstrap": set(BOOTSTRAP_HANDLER.findall(bootstrap_source)),
        "OfflineBattle": set(BATTLE_HANDLER.findall(battle_source)),
    }
    for module, source in extra_handlers.items():
        if module not in {"OfflineArena", "OfflineWorldBoss"}:
            handler_sets[module] = set(MODULE_HANDLER.findall(source))
    conflicts = []
    module_order = {"OfflineBootstrap": 0, "OfflineBattle": 1}
    for name in sorted(set().union(*handler_sets.values())):
        modules = sorted(
            (module for module, handlers in handler_sets.items() if name in handlers),
            key=lambda module: (module_order.get(module, 2), module),
        )
        if len(modules) > 1:
            conflicts.append({"request": name, "handlers": modules, "effective": effective[name]})
    entries = []
    for row in requests:
        name = row["Request"]
        handler = effective.get(name)
        call_sites = int(row["CallSites"])
        status = "implemented_local" if handler else "unimplemented"
        if handler == "OfflineSeals" and name in PARTIAL_SEAL_REQUESTS:
            status = "implemented_partial"
        if handler == "OfflineBag":
            if name == "UseItemReq":
                status = "implemented_partial"
            elif name == "SaleItemReq":
                status = "disabled_evidence"
        if handler == "OfflineChapterRewards" and name == "FetchSceneChapterRewardReq":
            status = "implemented_partial"
        if handler == "OfflineBadges" and name == "LevelupBadgeReq":
            status = "implemented_partial"
        gacha_partial = handler == "OfflineGacha" and name == "DoGachaReq"
        if gacha_partial:
            status = "implemented_partial"
        battle_boundary = BATTLE_BOUNDARIES.get(name) if handler == "OfflineBattle" else None
        if battle_boundary:
            status = "implemented_partial"
        expedition_boundary = EXPEDITION_BOUNDARIES.get(name) if handler == "OfflineExpedition" else None
        if expedition_boundary:
            status = "disabled_evidence"
        collection_boundary = CARD_COLLECTION_BOUNDARIES.get(name) if handler == "OfflineCardCollection" else None
        if collection_boundary:
            status = "implemented_partial"
        minigame_boundary = MINIGAME_BOUNDARIES.get(name) if handler == "OfflineHistoricalMiniGame" else None
        if minigame_boundary:
            status = "implemented_partial"
        market_boundary = MARKET_BOUNDARY if handler == "OfflineHistoricalMarket" and name == "ActivityStageShopBuyReq" else None
        if market_boundary:
            status = "implemented_partial"
        music_boundary = MUSIC_BOUNDARIES.get(name) if handler == "OfflineMusicPreferences" else None
        if music_boundary:
            status = "implemented_partial"
        arena_boundary = ARENA_BOUNDARIES.get(name) if "OfflineArena" in extra_handlers else None
        arena_disabled = ARENA_DISABLED.get(name) if "OfflineArena" in extra_handlers else None
        if arena_boundary:
            status = "implemented_partial"
        if arena_disabled:
            status = "disabled_evidence"
        boss_boundary = WORLD_BOSS_BOUNDARIES.get(name) if "OfflineWorldBoss" in extra_handlers else None
        boss_disabled = WORLD_BOSS_DISABLED.get(name) if "OfflineWorldBoss" in extra_handlers else None
        if boss_boundary:
            status = "implemented_partial"
        if boss_disabled:
            status = "disabled_evidence"
        entry = {
            "request": name,
            "message_id": int(row["MessageId"]),
            "call_sites": call_sites,
            "files": row["Files"],
            "called_by_client": call_sites > 0,
            "status": status,
            "handler": handler,
        }
        if battle_boundary:
            entry["notes"] = battle_boundary
        if expedition_boundary:
            entry["notes"] = expedition_boundary
        if gacha_partial:
            entry["notes"] = "新招募分配待核对，整笔暂挂。保留同存档、同会话、同序号的旧成功回执。"
        if collection_boundary:
            entry["notes"] = collection_boundary
        if minigame_boundary:
            entry["notes"] = minigame_boundary
        if market_boundary:
            entry["notes"] = market_boundary
        if music_boundary:
            entry["notes"] = music_boundary
        if arena_boundary:
            entry["notes"] = (entry["notes"] if "notes" in entry else "") + arena_boundary
        if arena_disabled:
            entry["notes"] = arena_disabled
        if boss_boundary:
            entry["notes"] = entry.get("notes", "") + boss_boundary
        if boss_disabled:
            entry["notes"] = boss_disabled
        entries.append(entry)
    implemented = sum(entry["status"] == "implemented_local" for entry in entries)
    partial = sum(entry["status"] == "implemented_partial" for entry in entries)
    disabled = sum(entry["status"] == "disabled_evidence" for entry in entries)
    routed = implemented + partial + disabled
    report = {
        "summary": {
            "total": len(entries),
            "implemented": implemented,
            "partial": partial,
            "disabled": disabled,
            "unimplemented": len(entries) - routed,
            "routed": routed,
        },
        "handler_conflicts": conflicts,
        "entries": entries,
    }
    if protocol_requests is not None:
        called_names = {entry["request"] for entry in entries}
        protocol_only = []
        for name in sorted(protocol_requests):
            if name in called_names:
                continue
            handler = effective.get(name)
            protocol_only.append({
                "request": name,
                "message_id": protocol_requests[name],
                "call_sites": 0,
                "files": "",
                "called_by_client": False,
                "status": "implemented_local" if handler else "not_called_by_client",
                "handler": handler,
            })
        report["protocol"] = {
            "defined": len(protocol_requests),
            "called": sum(entry["called_by_client"] for entry in entries),
            "uncalled": len(protocol_only),
            "uncalled_implemented": sum(
                entry["status"] == "implemented_local" for entry in protocol_only
            ),
        }
        report["protocol_only"] = protocol_only
    return report


def write_coverage(path: Path, report: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="生成《星落》本地 RPC 覆盖台账")
    parser.add_argument("--requests", type=Path, help="既有请求清单 CSV（兼容旧用法）")
    parser.add_argument("--proto", type=Path, help="客户端 Proto.lua，解析协议请求定义")
    parser.add_argument("--game-source", type=Path, help="客户端 lua 源码目录，扫描 Net.Send 调用点")
    parser.add_argument("--bootstrap", type=Path, required=True)
    parser.add_argument("--battle", type=Path, required=True)
    parser.add_argument("--module", action="append", default=[], metavar="NAME=PATH", help="额外离线 Lua 模块")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    extra_handlers = {}
    for declaration in args.module:
        module, separator, path = declaration.partition("=")
        if not separator or not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", module) or not path or module in extra_handlers:
            parser.error("--module 必须是唯一的 NAME=PATH")
        extra_handlers[module] = Path(path).read_text(encoding="utf-8")
    if args.requests is not None:
        if args.proto is not None or args.game_source is not None:
            parser.error("--requests 与 --proto/--game-source 只能二选一")
        with args.requests.open(encoding="utf-8-sig", newline="") as source:
            requests = list(csv.DictReader(source))
        protocol_requests = None
    else:
        if args.proto is None or args.game_source is None:
            parser.error("需要 --requests CSV，或同时提供 --proto 与 --game-source")
        protocol_requests = parse_proto_requests(args.proto.read_text(encoding="utf-8"))
        requests = build_request_rows(protocol_requests, collect_call_sites(args.game_source))
    bootstrap_source = args.bootstrap.read_text(encoding="utf-8")
    for module in REGISTERED_MODULES:
        if module not in extra_handlers and _module_handlers_registered(bootstrap_source, module):
            extra_handlers[module] = args.bootstrap.with_name(module + ".lua").read_text(encoding="utf-8")
    report = build_coverage(
        requests,
        bootstrap_source,
        args.battle.read_text(encoding="utf-8"),
        protocol_requests=protocol_requests,
        extra_handlers=extra_handlers,
    )
    write_coverage(args.output, report)
    print(json.dumps(report["summary"], ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
