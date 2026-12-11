"""Generate the old offline client's seed responses from the locked game configuration."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess

from google.protobuf import descriptor_pb2, descriptor_pool, json_format, message_factory


RESOURCE_VERSION = "134405862109014364"
DESCRIPTOR_SHA256 = "9f4bfddce967797b8d82cb83b190ab8e89049e33045c4e9c335f52703bc51481"
PROTO_SCHEMA_SHA256 = "41c8fbf3894ee81affcfa81f223bb0c79fb508f41128d7ca33bbe74f14f56dc4"
DEMO_UIN = 9_007_199_254_742_201
FIRST_CARD_UID = 9_007_199_254_743_201
DEMO_STAMP = 1_700_000_000
DEMO_NAME = "本地演示档"
GRANTS = {21000004: 100, 21000003: 10_000, 21010001: 50}
HOME_ALIAS = "GetSceneInfoHomeRsp"


def read_descriptor(path: Path) -> descriptor_pool.DescriptorPool:
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != DESCRIPTOR_SHA256:
        raise ValueError("descriptor SHA-256 does not match the frozen descriptor.json")
    descriptor = json_format.Parse(raw.decode("utf-8"), descriptor_pb2.FileDescriptorProto())
    pool = descriptor_pool.DescriptorPool()
    pool.Add(descriptor)
    return pool


def read_frozen_config(config: Path, lua: str | None) -> dict:
    if not config.is_dir() or not (config / "CardData.lua").is_file():
        raise ValueError("frozen Lua source directory is missing CardData.lua. Run reproduce.py prepare first")
    executable = lua or os.environ.get("LUA54") or shutil.which("lua5.4") or shutil.which("lua54")
    if not executable:
        raise ValueError("Lua 5.4 executable not found. Set LUA54 or pass --lua")
    result = subprocess.run(
        [executable, "-E", str(Path(__file__).with_name("public_demo_config.lua")), str(config.resolve())],
        capture_output=True, encoding="utf-8", errors="replace", timeout=60, check=False,
    )
    if result.returncode:
        raise ValueError(f"frozen Lua configuration failed to load or validate:\n{result.stderr.strip()}")
    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError as error:
        raise ValueError("frozen Lua calculator produced invalid JSON") from error


def response_payloads(config: dict) -> dict[str, dict]:
    cards = [dict(card, uin=DEMO_UIN, cardUid=FIRST_CARD_UID + index)
             for index, card in enumerate(config["cards"])]
    actor = {
        "uin": DEMO_UIN, "name": DEMO_NAME, "openId": "offline-demo", "deviceId": "offline-demo",
        "level": 1, "channel": "offline", "platform": 1, "curPlatform": 1,
        "createStamp": DEMO_STAMP, "loginDays": 1, "actorHead": {"fashionId": cards[0]["fashionId"]},
    }

    main = config["main"]
    prior = {"uin": DEMO_UIN, "stageId": main["prior"], "sceneType": 1,
             "chapterId": main["id"], "challengeCount": 1, "hpPercent": 10000}
    chapter = {"chapterId": main["id"], "stageOpenProgress": main["stage"], "stages": [prior]}
    main_scene = {"sceneType": 1, "currentChapter": main["id"], "currentStage": main["stage"],
                  "curChapterInfo": chapter, "currentStageOpen": True, "unlocked": True,
                  "inOpenTime": True, "totalPassed": 1}
    tower = config["tower"]
    tower_scene = {"sceneType": 2, "currentChapter": tower["id"], "currentStage": tower["stage"],
                   "curChapterInfo": {"chapterId": tower["id"], "stageOpenProgress": tower["stage"]},
                   "unlocked": False, "currentStageOpen": False, "inOpenTime": True}
    items = [{"itemUid": index, "uin": DEMO_UIN, "itemId": item_id, "count": GRANTS[item_id]}
             for index, item_id in enumerate(config["itemIds"], 1)]
    team = {"uin": DEMO_UIN, "teamId": 1, "name": "本地演示编队", "cardIds": [cards[0]["cardId"]]}

    return {
        "EnterGameRsp": {"actorExist": True, "actor": actor, "sysStamp": DEMO_STAMP,
                         "svrVersion": "2.0.0", "openSvrTime": DEMO_STAMP},
        "GetSceneInfoRsp": {"sceneInfos": [main_scene]},
        HOME_ALIAS: {"sceneInfos": [main_scene, tower_scene]},
        "GetChapterStageRsp": {"sceneChapters": [chapter]},
        "GetAllCardsRsp": {"cardList": cards},
        "GetItemsRsp": {"items": items},
        "GetCardAllTeamRsp": {"teams": [team]},
    }


def generate_seed(schema: Path, config: Path, output: Path, lua: str | None = None) -> dict:
    if output.name != "archive" or output.parent.name != "StarfallOffline":
        raise ValueError("output must end with StarfallOffline/archive")
    if os.path.lexists(output):
        raise ValueError(f"output already exists: {output}")

    pool = read_descriptor(schema)
    frozen = read_frozen_config(config, lua)
    files = {}
    responses = []
    for name, payload in response_payloads(frozen).items():
        message_type = "GetSceneInfoRsp" if name == HOME_ALIAS else name
        message_class = message_factory.GetMessageClass(pool.FindMessageTypeByName(message_type))
        message = json_format.ParseDict(payload, message_class())
        wire = message.SerializeToString(deterministic=True)
        files[f"{name}.pb"] = wire
        responses.append({"name": name, "message": message_type, "bytes": len(wire),
                          "sha256": hashlib.sha256(wire).hexdigest()})

    manifest = {
        "schema_version": 1, "resource_version": RESOURCE_VERSION,
        "source": "synthetic_public_demo", "localSimulation": True,
        "schema_sha256": DESCRIPTOR_SHA256, "proto_schema_sha256": PROTO_SCHEMA_SHA256,
        "frozen_lua_modules": frozen["modules"], "responses": responses,
        "starting_items": [{"item_id": item, "count": count, "source": "synthetic_initial_grant"}
                           for item, count in GRANTS.items()],
        "starting_progress": {"stage_id": frozen["main"]["prior"], "source": "synthetic_demo_prerequisite"},
    }
    files["manifest.json"] = (json.dumps(manifest, ensure_ascii=False, indent=2) + "\n").encode("utf-8")

    output.parent.mkdir(parents=True, exist_ok=True)
    output.mkdir()  # Reserve the new slot exclusively, including concurrent invocations.
    created = []
    try:
        for name, content in files.items():
            path = output / name
            with path.open("xb") as stream:
                created.append(path)
                stream.write(content)
    except OSError:
        for path in reversed(created):
            path.unlink()
        output.rmdir()
        raise
    return manifest


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--schema", required=True, type=Path, help="the frozen descriptor.json")
    parser.add_argument("--config", required=True, type=Path, help="the prepared original game-source-134405 directory")
    parser.add_argument("--output", required=True, type=Path, help="a new StarfallOffline/archive directory")
    parser.add_argument("--lua", help="Lua 5.4 executable (defaults to LUA54 or PATH)")
    args = parser.parse_args(argv)
    try:
        manifest = generate_seed(args.schema, args.config, args.output, args.lua)
    except (OSError, ValueError, subprocess.TimeoutExpired, json_format.ParseError) as error:
        parser.error(str(error))
    print(f"Generated {len(manifest['responses'])} synthetic demo responses in {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
