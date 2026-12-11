from __future__ import annotations

import argparse
import hashlib
import json
import os
import tempfile
from pathlib import Path

RESPONSES = ("EnterGameRsp", "GetSceneInfoRsp", "GetAllCardsRsp")
EXTENDED_RESPONSES = (
    "GetItemsRsp",
    "GetAllBadgesRsp",
    "GetCardAllTeamRsp",
    "GetAllCardFashionRsp",
    "GetAllShowFashionRsp",
    "GetSelfDetailInfoRsp",
    "GetGuideProgressRsp",
    "GetCardClickedStoryEventsRsp",
    "GetAllFinishedPlotsRsp",
    "GetStoryListRsp",
    "GetCommonTaskInfoRsp",
    "GetSupplyInfoRsp",
    "GetActivityAllRsp",
    "GetLimitChallengeInfoRsp",
    "GetStoryMonsterListRsp",
    "GetSealWearInfoRsp",
    "GetGachaInfoRsp",
    "GetActorSignInRsp",
    "GetFeatureScheduleRsp",
    "GetManorInfoSimpleRsp",
    "GetWorldBossAllInfoRsp",
    "ArenaGetAllRsp",
)


def _response(archive: Path, name: str, request_body: bytes | None = None) -> tuple[bytes, str | None, int]:
    source = json.loads((archive / "manifest.json").read_text(encoding="utf-8"))
    matches = [entry for entry in source.get("responses", []) if entry.get("response") == name]
    if request_body is not None and len(matches) > 1:
        expected = hashlib.sha256(request_body).hexdigest()
        matches = [entry for entry in matches if entry.get("request_body_sha256") == expected]
    if len(matches) != 1:
        raise ValueError(f"归档响应数量应为 1：{name}")
    entry = matches[0]
    relative = Path(entry["body_file"])
    if relative.is_absolute() or ".." in relative.parts:
        raise ValueError("归档响应路径越界")
    body = (archive / relative).read_bytes()
    if len(body) != entry["body_bytes"] or hashlib.sha256(body).hexdigest() != entry["body_sha256"]:
        raise ValueError(f"归档响应校验失败：{name}")
    return body, source.get("resource_version"), int(entry.get("ret_code", 0))


def export_seed(
    archive: Path,
    output: Path,
    *,
    home_archive: Path | None = None,
    chapter_archive: Path | None = None,
    extended_archive: Path | None = None,
    shop_archive: Path | None = None,
) -> dict:
    from tools.account_archive import HOME_SCENE_REQUEST, integer

    archive = Path(archive)
    output = Path(output)
    resource_version = json.loads((archive / "manifest.json").read_text(encoding="utf-8")).get("resource_version")
    selected = {}
    skipped = []

    def include(source: Path, alias: str, response: str, request_body: bytes | None = None, optional=False):
        if source is None:
            return
        try:
            body, version, ret_code = _response(Path(source), response, request_body)
        except ValueError as error:
            if optional and "数量应为 1" in str(error):
                return
            raise
        if version != resource_version:
            raise ValueError(f"补充归档资源版本不一致：{response}")
        if ret_code != 0:
            if not optional:
                raise ValueError(f"归档响应 ret_code 非零：{response}")
            skipped.append({"response": response, "ret_code": ret_code})
            return
        selected[alias] = body

    include(archive, "EnterGameRsp", "EnterGameRsp")
    include(archive, "GetSceneInfoRsp", "GetSceneInfoRsp", b"\x0a\x01\x01")
    include(archive, "GetAllCardsRsp", "GetAllCardsRsp")
    home_archive = Path(home_archive) if home_archive is not None else extended_archive
    chapter_archive = Path(chapter_archive) if chapter_archive is not None else extended_archive
    include(home_archive, "GetSceneInfoHomeRsp", "GetSceneInfoRsp", HOME_SCENE_REQUEST.body)
    include(chapter_archive, "GetChapterStageRsp", "GetChapterStageRsp", integer(1, 50000101))
    if extended_archive is not None:
        for chapter in (50000102, 50000103, 50000202):
            include(Path(extended_archive), f"GetChapterStage{chapter}Rsp", "GetChapterStageRsp", integer(1, chapter), optional=True)
        for name in EXTENDED_RESPONSES:
            include(Path(extended_archive), name, name, optional=True)
        include(Path(extended_archive), "GetShopInfoRsp", "GetShopInfoRsp", b"\x0a\x03\x01\x02\x07", optional=True)
    if shop_archive is not None:
        include(Path(shop_archive), "GetShopInfoRsp", "GetShopInfoRsp", b"\x0a\x03\x01\x02\x07")
    if output.exists():
        raise ValueError("导出目录已存在，不覆盖既有存档种子")
    output.parent.mkdir(parents=True, exist_ok=True)
    manifest = {
        "schema_version": 1,
        "resource_version": resource_version,
        "responses": list(selected),
        "skipped": skipped,
    }
    with tempfile.TemporaryDirectory(prefix=".archive-seed-", dir=output.parent) as work:
        target = Path(work) / "seed"
        target.mkdir()
        for name, body in selected.items():
            (target / f"{name}.pb").write_bytes(body)
        (target / "manifest.json").write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        os.replace(target, output)
    return manifest


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="导出已授权只读归档中的原始响应")
    parser.add_argument("archive", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--home-archive", type=Path)
    parser.add_argument("--chapter-archive", type=Path)
    parser.add_argument("--extended-archive", type=Path)
    parser.add_argument("--shop-archive", type=Path)
    args = parser.parse_args(argv)
    result = export_seed(
        args.archive,
        args.output,
        home_archive=args.home_archive,
        chapter_archive=args.chapter_archive,
        extended_archive=args.extended_archive,
        shop_archive=args.shop_archive,
    )
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
