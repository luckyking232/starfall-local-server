from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import zlib
from dataclasses import dataclass
from pathlib import Path, PurePosixPath
from zipfile import ZipFile

APK_PLAYER_ASSETS_PREFIX = "assets/PlayerAssets/"
DEFAULT_PACKAGE = "cn.haoplay.game.and.elpis"
DEFAULT_ADB = "adb"
EXTRACTION_MANIFEST = "extraction-manifest.json"
STAGING_MANIFEST = "staging-manifest.json"
CATEGORY_NAMES = ("Arts", "Data", "Other", "Video")
STAGING_TOPS = ("PlayerAssets", "Bundles")
REQUIRED_PLAYER_ASSETS = ("playerassets.assets", "playerassets.json", "versions.json")
CHUNK_SIZE = 8 * 1024 * 1024

PACKAGE_PATTERN = re.compile(r"^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$")
SAFE_REMOTE_PATH = re.compile(r"^/[A-Za-z0-9_./-]+$")
MD5_PATTERN = re.compile(r"^[0-9a-f]{32}$")
CATALOG_NAME_PATTERN = re.compile(r"^([a-z]+)_([0-9a-f]{32})\.json$")
BUNDLE_FILE_PATTERN = re.compile(r"^[0-9a-f]{32}\.bundle$")
SECRET_PATTERN = re.compile(r"(?i)(keystore|\.jks$|\.p12$|\.pem$|password|secret|credential)")
REMOTE_PATH_BATCH_LIMIT = 64


class ResourceImportError(RuntimeError):
    pass


@dataclass(frozen=True)
class StageEntry:
    relative: str
    source: Path
    size: int
    md5: str | None


@dataclass(frozen=True)
class StagePlan:
    entries: tuple[StageEntry, ...]
    info: dict


def _write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(temporary, path)


def _load_json(path: Path) -> dict:
    path = Path(path)
    if not path.is_file():
        raise ResourceImportError(f"文件不存在：{path}")
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        raise ResourceImportError(f"JSON 损坏：{path}: {error}") from error


def _hash_file(path: Path) -> str:
    digest = hashlib.md5()
    with Path(path).open("rb") as source:
        while chunk := source.read(CHUNK_SIZE):
            digest.update(chunk)
    return digest.hexdigest()


def _normalize_md5(text: str) -> str:
    cleaned = str(text).strip().lower().lstrip("*").strip()
    if not MD5_PATTERN.match(cleaned):
        raise ResourceImportError(f"MD5 格式不正确：{text!r}")
    return cleaned


def _guard_secret_name(name: str) -> None:
    if SECRET_PATTERN.search(name):
        raise ResourceImportError(f"拒绝纳入疑似秘密文件：{name}")


def _load_prior_extraction(path: Path) -> dict:
    path = Path(path)
    if not path.is_file():
        return {}
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return {}
    result = {}
    for item in data.get("files", ()):
        name = item.get("name")
        size = item.get("size")
        md5 = str(item.get("md5", "")).lower()
        if name and isinstance(size, int) and MD5_PATTERN.match(md5):
            result[name] = (size, md5)
    return result


def load_packed_keys(playerassets_json: Path) -> set:
    data = _load_json(playerassets_json)
    keys = set()
    for item in data.get("data", ()):
        key = str(item.get("key", "")).lower()
        if MD5_PATTERN.match(key):
            keys.add(key)
    if not keys:
        raise ResourceImportError(f"playerassets.json 中没有 packed 条目：{playerassets_json}")
    return keys


# ---------- extract-player-assets ----------

def _guard_extract_output(apk: Path, output: Path) -> None:
    apk_resolved = apk.resolve()
    output_resolved = output.resolve()
    if output_resolved == apk_resolved:
        raise ResourceImportError("输出目录不能是源 APK 本身")
    if output_resolved in apk_resolved.parents:
        raise ResourceImportError(f"输出目录不能包含源 APK：{output_resolved}")
    if output.exists() and not output.is_dir():
        raise ResourceImportError(f"输出路径已存在且不是目录：{output}")
    for ancestor in (output_resolved, *output_resolved.parents):
        if (ancestor / "snapshot.json").is_file():
            raise ResourceImportError(f"输出目录位于原镜像内，拒绝覆盖原镜像：{ancestor}")


def _safe_player_asset_name(filename: str) -> str:
    relative = filename[len(APK_PLAYER_ASSETS_PREFIX):]
    if (
        not relative
        or "/" in relative
        or "\\" in relative
        or ":" in relative
        or relative in {".", ".."}
    ):
        raise ResourceImportError(f"APK 条目路径不安全：{filename!r}")
    _guard_secret_name(relative)
    return relative


def extract_player_assets(apk: Path, expected_md5: str, output: Path) -> dict:
    apk = Path(apk)
    output = Path(output)
    expected = _normalize_md5(expected_md5)
    if not apk.is_file():
        raise ResourceImportError(f"APK 不存在：{apk}")
    _guard_extract_output(apk, output)
    actual = _hash_file(apk)
    if actual != expected:
        raise ResourceImportError(f"APK MD5 不符：expected={expected}, actual={actual}")
    prior = _load_prior_extraction(output / EXTRACTION_MANIFEST)
    target_dir = output / "PlayerAssets"
    entries = []
    with ZipFile(apk) as archive:
        infos = [
            info for info in archive.infolist()
            if info.filename.startswith(APK_PLAYER_ASSETS_PREFIX) and not info.is_dir()
        ]
        if not infos:
            raise ResourceImportError(f"APK 中未找到 {APK_PLAYER_ASSETS_PREFIX} 资源")
        for info in infos:
            name = _safe_player_asset_name(info.filename)
            target = target_dir / name
            if target.exists():
                prior_entry = prior.get(name)
                if prior_entry is not None and prior_entry[0] == info.file_size:
                    entries.append({
                        "name": name, "size": info.file_size,
                        "md5": prior_entry[1], "status": "skipped",
                    })
                    continue
                if target.stat().st_size != info.file_size:
                    raise ResourceImportError(
                        f"已存在文件大小不符：{target}（{target.stat().st_size} != {info.file_size}）"
                    )
                digest = hashlib.md5()
                crc = 0
                with target.open("rb") as source:
                    while chunk := source.read(CHUNK_SIZE):
                        digest.update(chunk)
                        crc = zlib.crc32(chunk, crc)
                if crc & 0xFFFFFFFF != info.CRC:
                    raise ResourceImportError(f"已存在文件内容与 APK 不符：{target}")
                entries.append({
                    "name": name, "size": info.file_size,
                    "md5": digest.hexdigest(), "status": "adopted",
                })
                continue
            target_dir.mkdir(parents=True, exist_ok=True)
            temporary = target.with_name(target.name + ".part")
            digest = hashlib.md5()
            with archive.open(info) as source, temporary.open("wb") as sink:
                while chunk := source.read(CHUNK_SIZE):
                    digest.update(chunk)
                    sink.write(chunk)
            if temporary.stat().st_size != info.file_size:
                temporary.unlink(missing_ok=True)
                raise ResourceImportError(f"解压大小不符：{name}")
            os.replace(temporary, target)
            entries.append({
                "name": name, "size": info.file_size,
                "md5": digest.hexdigest(), "status": "extracted",
            })
    manifest = {
        "source_apk_name": apk.name,
        "source_apk_md5": actual,
        "source_apk_size": apk.stat().st_size,
        "prefix": APK_PLAYER_ASSETS_PREFIX,
        "files": entries,
    }
    _write_json(output / EXTRACTION_MANIFEST, manifest)
    return manifest


# ---------- stage ----------

def build_stage_plan(mirror: Path, player_assets: Path, *, resolve_md5: bool = True) -> StagePlan:
    mirror = Path(mirror)
    player_assets = Path(player_assets)
    snapshot = _load_json(mirror / "snapshot.json")
    pa_dir = player_assets / "PlayerAssets"
    for required in REQUIRED_PLAYER_ASSETS:
        if not (pa_dir / required).is_file():
            raise ResourceImportError(f"PlayerAssets 缺少必需文件：{pa_dir / required}")
    packed = load_packed_keys(pa_dir / "playerassets.json")
    extraction_md5 = _load_prior_extraction(player_assets / EXTRACTION_MANIFEST)
    entries = []
    pa_files = sorted(path for path in pa_dir.iterdir() if path.is_file())
    for path in pa_files:
        _guard_secret_name(path.name)
        size = path.stat().st_size
        md5 = None
        prior = extraction_md5.get(path.name)
        if prior is not None and prior[0] == size:
            md5 = prior[1]
        elif resolve_md5:
            md5 = _hash_file(path)
        entries.append(StageEntry(f"PlayerAssets/{path.name}", path, size, md5))
    versions_path = mirror / "versions-cdn.json"
    if not versions_path.is_file():
        versions_path = mirror / "versions.json"
    version_data = _load_json(versions_path)
    if int(version_data.get("timestamp", -1)) != int(snapshot["timestamp"]):
        raise ResourceImportError("镜像 versions.json 时间戳与 snapshot.json 不一致")
    update_info = snapshot.get("update_info", {})
    if "size" in update_info and versions_path.stat().st_size != int(update_info["size"]):
        raise ResourceImportError("CDN 版本文件大小不符，不能使用重新格式化的 versions.json")
    if "hash" in update_info and _hash_file(versions_path) != str(update_info["hash"]).lower():
        raise ResourceImportError("CDN 版本文件 MD5 不符，不能使用重新格式化的 versions.json")
    entries.append(StageEntry(
        "Bundles/versions.json", versions_path,
        versions_path.stat().st_size,
        _hash_file(versions_path) if resolve_md5 else None,
    ))
    version_info = {str(item["name"]): item for item in snapshot["version_data"]["data"]}
    remote_names = snapshot["catalog_remote_names"]
    for category in CATEGORY_NAMES:
        remote = str(remote_names.get(category, ""))
        info = version_info.get(category)
        match = CATALOG_NAME_PATTERN.match(remote)
        if info is None or match is None or match.group(1) != category.lower():
            raise ResourceImportError(f"镜像目录远端文件名不符：{category} -> {remote!r}")
        expected_hash = str(info["hash"]).lower()
        if match.group(2) != expected_hash:
            raise ResourceImportError(f"镜像目录哈希不符：{remote}（期望 {expected_hash}）")
        source = mirror / "catalogs" / f"{category}.json"
        if not source.is_file() or source.stat().st_size != int(info["size"]):
            raise ResourceImportError(f"镜像目录文件缺失或大小不符：{source}")
        entries.append(StageEntry(f"Bundles/{remote}", source, int(info["size"]), expected_hash))
    bundles = snapshot["bundles"]
    non_packed = [item for item in bundles if str(item["hash"]).lower() not in packed]
    for item in sorted(non_packed, key=lambda bundle: str(bundle["hash"]).lower()):
        digest = str(item["hash"]).lower()
        if not MD5_PATTERN.match(digest):
            raise ResourceImportError(f"bundle 哈希不合法：{digest!r}")
        source = mirror / "bundles" / f"{digest}.bundle"
        if not source.is_file() or source.stat().st_size != int(item["size"]):
            raise ResourceImportError(f"镜像 bundle 缺失或大小不符：{source}")
        entries.append(StageEntry(f"Bundles/{digest}.bundle", source, int(item["size"]), digest))
    info = {
        "snapshot_timestamp": int(snapshot["timestamp"]),
        "packed_keys": len(packed),
        "packed_overlap": len(bundles) - len(non_packed),
        "staged_bundles": len(non_packed),
        "player_assets_files": len(pa_files),
        "version_files": 1 + len(CATEGORY_NAMES),
    }
    return StagePlan(entries=tuple(entries), info=info)


def _scan_staging_files(staging: Path) -> set:
    found = set()
    for top in STAGING_TOPS:
        top_dir = staging / top
        if not top_dir.is_dir():
            continue
        for path in top_dir.rglob("*"):
            if path.is_file():
                found.add(f"{top}/{path.relative_to(top_dir).as_posix()}")
    return found


def stage(mirror: Path, player_assets: Path, output: Path) -> dict:
    mirror = Path(mirror)
    player_assets = Path(player_assets)
    output = Path(output)
    output_resolved = output.resolve()
    for protected in (mirror.resolve(), player_assets.resolve()):
        if output_resolved == protected or protected in output_resolved.parents:
            raise ResourceImportError(f"暂存目录不能位于输入目录内：{output}")
    plan = build_stage_plan(mirror, player_assets)
    planned = {entry.relative: entry for entry in plan.entries}
    extras = sorted(_scan_staging_files(output) - set(planned))
    if extras:
        raise ResourceImportError(f"暂存目录存在计划外文件，拒绝静默扩大范围：{extras}")
    methods = {}
    for entry in plan.entries:
        destination = output / entry.relative
        if destination.exists():
            if os.path.samefile(destination, entry.source) or destination.stat().st_size == entry.size:
                methods[entry.relative] = "skipped"
                continue
            raise ResourceImportError(
                f"暂存文件与预期不符：{destination}"
                f"（{destination.stat().st_size} != {entry.size}），请删除后重新暂存"
            )
        destination.parent.mkdir(parents=True, exist_ok=True)
        try:
            os.link(entry.source, destination)
            methods[entry.relative] = "hardlink"
        except OSError:
            shutil.copyfile(entry.source, destination)
            methods[entry.relative] = "copied"
    manifest = {
        "version": 1,
        **plan.info,
        "files": [
            {
                "path": entry.relative,
                "source": str(entry.source.resolve()),
                "size": entry.size,
                "md5": entry.md5,
                "method": methods[entry.relative],
            }
            for entry in plan.entries
        ],
    }
    _write_json(output / STAGING_MANIFEST, manifest)
    return manifest


# ---------- verify ----------

def _validate_manifest_relative(relative) -> str:
    if not isinstance(relative, str) or not relative:
        raise ResourceImportError(f"清单路径为空或不合法：{relative!r}")
    pure = PurePosixPath(relative)
    if pure.is_absolute() or "\\" in relative or ":" in relative or ".." in pure.parts:
        raise ResourceImportError(f"清单路径不安全：{relative!r}")
    if pure.parts[0] not in STAGING_TOPS:
        raise ResourceImportError(f"清单路径超出 PlayerAssets/Bundles 范围：{relative!r}")
    _guard_secret_name(relative)
    return relative


def _load_staging_manifest(staging: Path) -> dict:
    path = Path(staging) / STAGING_MANIFEST
    if not path.is_file():
        raise ResourceImportError(f"缺少暂存清单：{path}")
    data = _load_json(path)
    files = data.get("files")
    if not isinstance(files, list) or not files:
        raise ResourceImportError(f"暂存清单为空或损坏：{path}")
    seen = set()
    for entry in files:
        relative = _validate_manifest_relative(entry.get("path"))
        if relative in seen:
            raise ResourceImportError(f"清单路径重复：{relative}")
        seen.add(relative)
        if not MD5_PATTERN.match(str(entry.get("md5", "")).lower()):
            raise ResourceImportError(f"清单 MD5 不合法：{relative}")
        if not isinstance(entry.get("size"), int) or entry["size"] < 0:
            raise ResourceImportError(f"清单大小不合法：{relative}")
    return data


def verify_staging(staging: Path, *, full: bool = False) -> dict:
    staging = Path(staging)
    manifest = _load_staging_manifest(staging)
    expected = {entry["path"]: entry for entry in manifest["files"]}
    missing = []
    corrupt = []
    for relative, entry in expected.items():
        path = staging / relative
        if not path.is_file():
            missing.append(relative)
        elif path.stat().st_size != entry["size"]:
            corrupt.append(relative)
        elif full and _hash_file(path) != entry["md5"].lower():
            corrupt.append(relative)
    extra = sorted(_scan_staging_files(staging) - set(expected))
    packed_json = staging / "PlayerAssets" / "playerassets.json"
    packed = load_packed_keys(packed_json) if packed_json.is_file() else set()
    conflicts = sorted(
        relative
        for relative in set(expected) | set(extra)
        if relative.startswith("Bundles/") and PurePosixPath(relative).stem in packed
    )
    return {
        "ok": not (missing or corrupt or extra or conflicts),
        "full": full,
        "checked": len(expected),
        "missing": sorted(missing),
        "corrupt": sorted(corrupt),
        "extra": extra,
        "packed_conflicts": conflicts,
    }


# ---------- 设备侧（adb 通过注入 runner 调用，便于模拟测试） ----------

def validate_package(package: str) -> str:
    if not PACKAGE_PATTERN.match(str(package)):
        raise ResourceImportError(f"包名不合法：{package!r}")
    return package


def _validate_remote_path(path: str, label: str) -> str:
    path = str(path).rstrip("/")
    if not SAFE_REMOTE_PATH.match(path) or ".." in PurePosixPath(path).parts:
        raise ResourceImportError(f"{label}不安全：{path!r}")
    return path


def default_device_root(package: str) -> str:
    return f"/sdcard/Android/data/{package}/files"


def validate_device_root(device_root: str, package: str) -> str:
    root = _validate_remote_path(device_root, "设备目录")
    prefix = f"/sdcard/Android/data/{validate_package(package)}/"
    if not root.startswith(prefix):
        raise ResourceImportError(f"设备目录必须位于 {prefix} 下：{root}")
    return root


def _find_exec_command(root: str, exec_tail: str) -> str:
    return (
        f"find '{root}/PlayerAssets' '{root}/Bundles' -type f "
        f"-exec {exec_tail} {{}} + 2>/dev/null"
    )


def _relative_device_path(path: str, root: str) -> str | None:
    prefix = root.rstrip("/") + "/"
    if not path.startswith(prefix):
        return None
    relative = path[len(prefix):]
    pure = PurePosixPath(relative)
    if ".." in pure.parts or not pure.parts or pure.parts[0] not in STAGING_TOPS:
        return None
    return relative


def parse_md5sum_output(text: str) -> dict:
    result = {}
    for line in text.splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split(None, 1)
        if len(parts) != 2 or not MD5_PATTERN.match(parts[0].lower()):
            continue
        path = parts[1].strip()
        if path.startswith("*"):
            path = path[1:].strip()
        if path.startswith("./"):
            path = path[2:]
        if path:
            result[path] = parts[0].lower()
    return result


def list_remote_files(run, device_root: str) -> dict:
    output = run(["exec-out", _find_exec_command(device_root, "stat -c '%s %n'")])
    sizes = {}
    for line in output.splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split(None, 1)
        if len(parts) != 2 or not parts[0].isdigit():
            continue
        relative = _relative_device_path(parts[1].strip(), device_root)
        if relative is not None:
            sizes[relative] = int(parts[0])
    return sizes


def _chunks(items: list, size: int):
    for index in range(0, len(items), size):
        yield items[index:index + size]


def remote_md5s(run, device_root: str, paths: list | None = None) -> dict:
    if paths is not None and not paths:
        return {}
    if paths is None or len(paths) > REMOTE_PATH_BATCH_LIMIT:
        output = run(["exec-out", _find_exec_command(device_root, "md5sum")])
    else:
        quoted = " ".join(f"'{path}'" for path in paths)
        output = run(["exec-out", f"md5sum {quoted}"])
    result = {}
    for path, digest in parse_md5sum_output(output).items():
        relative = _relative_device_path(path, device_root)
        if relative is not None:
            result[relative] = digest
    if paths is not None:
        requested = set()
        for path in paths:
            relative = _relative_device_path(path, device_root)
            if relative is not None:
                requested.add(relative)
        result = {relative: digest for relative, digest in result.items() if relative in requested}
    return result


def verify_device(run, staging: Path, device_root: str) -> dict:
    staging = Path(staging)
    manifest = _load_staging_manifest(staging)
    expected = {entry["path"]: entry for entry in manifest["files"]}
    sizes = list_remote_files(run, device_root)
    digests = remote_md5s(run, device_root)
    missing = []
    corrupt = []
    for relative, entry in expected.items():
        if relative not in sizes:
            missing.append(relative)
        elif sizes[relative] != entry["size"] or digests.get(relative) != entry["md5"].lower():
            corrupt.append(relative)
    extra = sorted(relative for relative in sizes if relative not in expected)
    packed_json = staging / "PlayerAssets" / "playerassets.json"
    packed = load_packed_keys(packed_json) if packed_json.is_file() else set()
    conflicts = sorted(
        relative
        for relative in sizes
        if relative.startswith("Bundles/") and PurePosixPath(relative).stem in packed
    )
    return {
        "ok": not (missing or corrupt or extra or conflicts),
        "device_root": device_root,
        "checked": len(expected),
        "missing": sorted(missing),
        "corrupt": sorted(corrupt),
        "extra": extra,
        "packed_conflicts": conflicts,
    }


# ---------- push ----------

def push(
    run,
    staging: Path,
    package: str,
    *,
    device_root: str | None = None,
    quarantine: str | None = None,
    full: bool = False,
) -> dict:
    staging = Path(staging)
    validate_package(package)
    root = validate_device_root(device_root or default_device_root(package), package)
    staging_report = verify_staging(staging, full=full)
    if not staging_report["ok"]:
        raise ResourceImportError(
            "暂存校验未通过，拒绝推送："
            + json.dumps(staging_report, ensure_ascii=False)
        )
    manifest = _load_staging_manifest(staging)
    packed = load_packed_keys(staging / "PlayerAssets" / "playerassets.json")
    remote_sizes = list_remote_files(run, root)
    conflicts = sorted(
        relative
        for relative in remote_sizes
        if relative.startswith("Bundles/") and PurePosixPath(relative).stem in packed
    )
    quarantined = []
    if conflicts:
        if quarantine is None:
            raise ResourceImportError(
                f"设备 Bundles/ 存在 packed 冲突文件，默认拒绝推送：{conflicts}；"
                "如确认内容为已知镜像，请使用 --quarantine 指定设备备份目录"
            )
        quarantine = _validate_remote_path(quarantine, "隔离目录")
        names = {}
        for relative in conflicts:
            name = PurePosixPath(relative).name
            if not BUNDLE_FILE_PATTERN.match(name):
                raise ResourceImportError(f"冲突文件名不是已验证的 bundle 哈希，拒绝隔离：{relative}")
            names[relative] = name
        digests = remote_md5s(run, root, paths=[f"{root}/{relative}" for relative in conflicts])
        mismatched = [
            relative for relative in conflicts
            if digests.get(relative) != PurePosixPath(relative).stem
        ]
        if mismatched:
            raise ResourceImportError(f"冲突文件内容与已知镜像不符，拒绝隔离：{mismatched}")
        run(["shell", f"mkdir -p '{quarantine}'"])
        for chunk in _chunks([names[relative] for relative in conflicts], REMOTE_PATH_BATCH_LIMIT):
            checks = " && ".join(f"test ! -e '{quarantine}/{name}'" for name in chunk)
            try:
                run(["shell", checks])
            except ResourceImportError as error:
                raise ResourceImportError(
                    f"隔离目录已存在同名备份，拒绝覆盖：{quarantine}"
                ) from error
        for relative in conflicts:
            run(["shell", f"mv '{root}/{relative}' '{quarantine}/'"])
            quarantined.append(relative)
    expected = {entry["path"]: entry for entry in manifest["files"]}
    unknown = sorted(
        relative for relative in remote_sizes
        if relative not in expected and relative not in quarantined
    )
    size_matching = any(
        remote_sizes.get(relative) == entry["size"]
        for relative, entry in expected.items()
    )
    remote_digests = remote_md5s(run, root) if size_matching else {}
    pending = {
        relative: entry for relative, entry in expected.items()
        if remote_sizes.get(relative) != entry["size"]
        or remote_digests.get(relative) != entry["md5"].lower()
    }
    pushed = 0
    pushed_directories = []
    if pending:
        run(["shell", f"mkdir -p '{root}/PlayerAssets' '{root}/Bundles'"])
        for top in STAGING_TOPS:
            entries_top = [
                entry for relative, entry in pending.items()
                if relative.startswith(top + "/")
            ]
            if not entries_top:
                continue
            total_top = sum(1 for relative in expected if relative.startswith(top + "/"))
            if len(entries_top) == total_top:
                run(["push", str(staging / top), f"{root}/"])
                pushed += len(entries_top)
                pushed_directories.append(top)
            else:
                for entry in sorted(entries_top, key=lambda item: item["path"]):
                    run(["push", str(staging / entry["path"]), f"{root}/{entry['path']}"])
                    pushed += 1
    return {
        "ok": True,
        "package": package,
        "device_root": root,
        "pushed": pushed,
        "skipped": len(expected) - pushed,
        "pushed_directories": pushed_directories,
        "quarantined": quarantined,
        "unknown_remote_left_alone": unknown,
    }


# ---------- CLI ----------

def _subprocess_runner(adb: str, serial: str | None = None):
    prefix = [str(adb)] + (["-s", serial] if serial else [])

    def run(tail: list) -> str:
        completed = subprocess.run(prefix + list(tail), capture_output=True)
        if completed.returncode != 0:
            raise ResourceImportError(
                f"adb 命令失败：{tail!r}\n{completed.stderr.decode('utf-8', 'replace')}"
            )
        return completed.stdout.decode("utf-8", "replace")

    return run


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="《星落》安卓外置资源导入")
    subparsers = parser.add_subparsers(dest="command", required=True)

    extract_parser = subparsers.add_parser("extract-player-assets")
    extract_parser.add_argument("--apk", type=Path, required=True)
    extract_parser.add_argument("--expected-md5", required=True)
    extract_parser.add_argument("--output", type=Path, required=True)

    stage_parser = subparsers.add_parser("stage")
    stage_parser.add_argument("--mirror", type=Path, required=True)
    stage_parser.add_argument("--player-assets", type=Path, required=True)
    stage_parser.add_argument("--output", type=Path, required=True)

    verify_parser = subparsers.add_parser("verify")
    verify_parser.add_argument("--staging", type=Path, required=True)
    verify_parser.add_argument("--full", action="store_true")
    verify_parser.add_argument("--device", action="store_true")
    verify_parser.add_argument("--adb", default=DEFAULT_ADB)
    verify_parser.add_argument("--serial")
    verify_parser.add_argument("--package", default=DEFAULT_PACKAGE)
    verify_parser.add_argument("--device-root")

    push_parser = subparsers.add_parser("push")
    push_parser.add_argument("--staging", type=Path, required=True)
    push_parser.add_argument("--package", default=DEFAULT_PACKAGE)
    push_parser.add_argument("--device-root")
    push_parser.add_argument("--adb", default=DEFAULT_ADB)
    push_parser.add_argument("--serial")
    push_parser.add_argument("--full", action="store_true")
    push_parser.add_argument("--quarantine")

    args = parser.parse_args(argv)
    try:
        if args.command == "extract-player-assets":
            report = extract_player_assets(args.apk, args.expected_md5, args.output)
            print(json.dumps(report, ensure_ascii=False, indent=2))
            return 0
        if args.command == "stage":
            manifest = stage(args.mirror, args.player_assets, args.output)
            summary = {key: value for key, value in manifest.items() if key != "files"}
            summary["files"] = len(manifest["files"])
            print(json.dumps(summary, ensure_ascii=False, indent=2))
            return 0
        if args.command == "verify":
            report = verify_staging(args.staging, full=args.full)
            if args.device:
                root = validate_device_root(
                    args.device_root or default_device_root(args.package),
                    validate_package(args.package),
                )
                report["device"] = verify_device(
                    _subprocess_runner(args.adb, args.serial), args.staging, root,
                )
            print(json.dumps(report, ensure_ascii=False, indent=2))
            ok = report["ok"] and (not args.device or report["device"]["ok"])
            return 0 if ok else 1
        if args.command == "push":
            report = push(
                _subprocess_runner(args.adb, args.serial),
                args.staging,
                args.package,
                device_root=args.device_root,
                quarantine=args.quarantine,
                full=args.full,
            )
            print(json.dumps(report, ensure_ascii=False, indent=2))
            return 0 if report["ok"] else 1
    except ResourceImportError as error:
        print(f"错误：{error}", file=sys.stderr)
        return 1
    raise AssertionError("unreachable")


if __name__ == "__main__":
    raise SystemExit(main())
