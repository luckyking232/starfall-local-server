"""Generate the old offline client's seed responses from the locked game configuration."""

from __future__ import annotations

import argparse
import ctypes
import errno
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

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
CONFIG_LOCK = Path(__file__).with_name("public_demo_config-lock.json")


def read_descriptor(path: Path) -> descriptor_pool.DescriptorPool:
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != DESCRIPTOR_SHA256:
        raise ValueError("descriptor SHA-256 does not match the frozen descriptor.json")
    descriptor = json_format.Parse(raw.decode("utf-8"), descriptor_pb2.FileDescriptorProto())
    pool = descriptor_pool.DescriptorPool()
    pool.Add(descriptor)
    return pool


def read_frozen_config(config: Path, lua: str | None) -> dict:
    lock_bytes = CONFIG_LOCK.read_bytes()
    lock = json.loads(lock_bytes)
    if lock["schema_version"] != 1 or lock["resource_version"] != RESOURCE_VERSION:
        raise ValueError("frozen Lua lock version does not match this seed generator")
    modules = lock["modules"]
    verified_sources = []
    for name, expected in modules.items():
        try:
            raw = (config / name).read_bytes()
        except FileNotFoundError as error:
            raise ValueError(f"frozen Lua module is missing: {name}. Run reproduce.py prepare first") from error
        if hashlib.sha256(raw).hexdigest() != expected:
            raise ValueError(f"frozen Lua module {name} does not match its locked SHA-256")
        # Pass the exact validated bytes, without reopening input paths in the Lua process.
        verified_sources.append(f"{Path(name).stem} {raw.hex()}\n".encode("ascii"))

    executable = lua or os.environ.get("LUA54") or shutil.which("lua5.4") or shutil.which("lua54")
    if not executable:
        raise ValueError("Lua 5.4 executable not found. Set LUA54 or pass --lua")
    result = subprocess.run(
        [executable, "-E", str(Path(__file__).with_name("public_demo_config.lua"))],
        input=b"".join(verified_sources), capture_output=True, timeout=60, check=False,
    )
    if result.returncode:
        error = result.stderr.decode("utf-8", errors="replace").strip()
        raise ValueError(f"frozen Lua configuration failed to load or validate:\n{error}")
    try:
        frozen = json.loads(result.stdout)
    except json.JSONDecodeError as error:
        raise ValueError("frozen Lua calculator produced invalid JSON") from error
    if frozen["modules"] != sorted(modules):
        raise ValueError("frozen Lua calculator did not use the locked set of modules")
    frozen["lock_sha256"] = hashlib.sha256(lock_bytes).hexdigest()
    return frozen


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


def rename_new_directory(source: Path, output: Path) -> None:
    if os.name == "nt":
        os.rename(source, output)  # A Windows rename fails if the destination exists.
        return

    # A regular POSIX rename can replace an existing empty directory.
    libc = ctypes.CDLL(None, use_errno=True)
    if sys.platform.startswith("linux") and hasattr(libc, "renameat2"):
        at_fdcwd, rename_noreplace = -100, 1
        result = libc.renameat2(at_fdcwd, os.fsencode(source), at_fdcwd, os.fsencode(output), rename_noreplace)
    else:
        raise OSError(errno.ENOSYS, "atomic no-replace directory rename is unavailable", output)
    if result != 0:
        number = ctypes.get_errno()
        raise OSError(number, os.strerror(number), output)


def publish_archive(output: Path, files: dict[str, bytes]) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    parent = output.parent.resolve(strict=True)
    staging = Path(tempfile.mkdtemp(prefix=".public-demo-", dir=parent))
    created = staging.lstat()
    try:
        for name, data in files.items():
            with (staging / name).open("xb") as stream:
                stream.write(data)
        for name, data in files.items():
            if (staging / name).read_bytes() != data:
                raise OSError(f"failed to verify staged seed file: {name}")
        rename_new_directory(staging, parent / output.name)
    finally:
        if staging.is_dir() and staging.resolve() == staging and os.path.samestat(created, staging.lstat()):
            # Only remove our own files. Leave an unexpected directory or entry untouched.
            for name in files:
                (staging / name).unlink(missing_ok=True)
            staging.rmdir()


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
        "frozen_lua_modules": frozen["modules"], "frozen_lua_lock_sha256": frozen["lock_sha256"],
        "responses": responses,
        "starting_items": [{"item_id": item, "count": count, "source": "synthetic_initial_grant"}
                           for item, count in GRANTS.items()],
        "starting_progress": {"stage_id": frozen["main"]["prior"], "source": "synthetic_demo_prerequisite"},
    }
    files["manifest.json"] = (json.dumps(manifest, ensure_ascii=False, indent=2) + "\n").encode("utf-8")

    publish_archive(output, files)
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
