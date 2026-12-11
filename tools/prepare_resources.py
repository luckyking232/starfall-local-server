"""Verify the frozen checkout, restore the original APK and prepare test references."""

import argparse
import hashlib
import os
from pathlib import Path
import re
import tempfile

from . import build, project_inputs as inputs, resource_chunks
from .host_lua import translate as _host_lua


# These original consumers and tables are exercised by tests/lua/runtime_test.lua.
LUA_CONSUMERS = """
ActorData ActorMgr ActorService AdventureData AdventureService CardData CardMgr CardService
Class CurrencyReturnWindow DailySupplyData DailySupplyService
EnterClampUtil ErrorCode GlobalConst Handler LoginData LoginMgr LoginService LoginWindow MsgWaiter
MusicPlaybackData MusicPlaybackService Net
PlotPlayData PlotPlayService Proto Protoc SealService SignData SignService StoryMgr StoryService TableData
""".split()
LUA_CONFIG_BUNDLE = "Bundles/904ee34c766c4bfeb496b9ebe55a1571.bundle"
LUA_CONFIG_SHA256 = "5a0d472218c939ad3aae2b5698112a11ae0e614ec63ce00629a3db98db001aad"
LUA_TABLES = """
BaseAttribute BaseCard BaseCardGradeUp BaseCardLevelUp BaseCardLevelUpCost BaseCardQualityUp
BaseFashion BaseFeature BaseSkillLevelUp
""".split()
SHA256 = re.compile(r"[0-9a-f]{64}")
PART_NAME = re.compile(r"part-[0-9]{5,}\.bin")


def _resource_file(root: Path, relative: str) -> Path:
    path = root / relative
    resolved = build.input_path(path, "resource inventory file", within=root)
    if resolved != path or path.is_symlink():
        raise ValueError(f"redirected resource inventory file: {relative}")
    return resolved


def _inventory_files(value: dict) -> dict[str, tuple[int, str]]:
    rows = value.get("files")
    if not isinstance(rows, list):
        raise ValueError("resource inventory files must be a list")
    result, seen = {}, set()
    for row in rows:
        if not isinstance(row, dict):
            raise ValueError("invalid resource inventory entry")
        path, size, digest = (row.get(field) for field in ("path", "size", "sha256"))
        if (not isinstance(path, str) or path.casefold() in seen or type(size) is not int or size < 0
                or not isinstance(digest, str) or not SHA256.fullmatch(digest)):
            raise ValueError(f"invalid or duplicate resource inventory entry: {path!r}")
        seen.add(path.casefold())
        result[path] = size, digest
    return result


def _manifest_bytes(root: Path, relative: str, files: dict[str, tuple[int, str]]) -> bytes:
    data = _resource_file(root, relative).read_bytes()
    if (len(data), hashlib.sha256(data).hexdigest()) != files.get(relative):
        raise ValueError(f"resource inventory mismatch: {relative}")
    return data


def _verify_inventory(root: Path, expected_apk: tuple[int, str], expected_inventory_sha256: str) -> Path:
    contents = _resource_file(root, "inventory.json").read_bytes()
    if hashlib.sha256(contents).hexdigest() != expected_inventory_sha256:
        raise ValueError("resource checkout does not match the fixed resource inventory SHA-256")
    inventory = build.read_json(contents)
    if (not isinstance(inventory, dict) or type(inventory.get("schema")) is not int or inventory["schema"] != 1
            or inventory.get("resourceVersion") != inputs.RESOURCE_VERSION
            or inventory.get("stageRoot") != inputs.FROZEN_STAGE):
        raise ValueError("invalid resource inventory schema, stage root or frozen resource version")
    manifest_name = inputs.APK_MANIFEST
    if inventory.get("officialApk") != dict(manifest=manifest_name, size=expected_apk[0], sha256=expected_apk[1]):
        raise ValueError("resource inventory does not match the fixed official APK identity")
    files = _inventory_files(inventory)

    stage_name = f"{inputs.FROZEN_STAGE}/{inputs.STAGE_MANIFEST}"
    stage_manifest = _manifest_bytes(root, stage_name, files)
    stage = {f"{inputs.FROZEN_STAGE}/{name}": size for name, (size, _) in build.stage_rows(stage_manifest).items()
             if name.startswith("Bundles/")}

    manifest = build.read_json(_manifest_bytes(root, manifest_name, files))
    if (not isinstance(manifest, dict) or (manifest.get("size"), manifest.get("sha256")) != expected_apk
            or type(manifest.get("schema")) is not int or manifest["schema"] != 1
            or not isinstance(manifest.get("parts"), list)):
        raise ValueError("chunk manifest does not match the fixed official APK identity")
    parts = {}
    base = manifest_name.rsplit("/", 1)[0]
    for part in manifest["parts"]:
        if not isinstance(part, dict) or not isinstance(part.get("path"), str) or not PART_NAME.fullmatch(part["path"]):
            raise ValueError("invalid part in the official APK inventory")
        name = f"{base}/{part['path']}"
        if name in parts or (part.get("size"), part.get("sha256")) != files.get(name):
            raise ValueError(f"official APK chunk inventory mismatch: {name}")
        parts[name] = files[name]

    expected = {stage_name, manifest_name, *stage, *parts}
    physical = {path.relative_to(root).as_posix() for location in (inputs.FROZEN_STAGE, base)
                for path in (root / location).rglob("*") if not path.is_dir() or path.is_symlink()}
    if files.keys() != expected or physical != expected:
        raise ValueError("resource inventory must list exactly the frozen inputs and official APK chunks")
    for name, size in stage.items():
        if build.hash_file(_resource_file(root, name))[:2] != files[name] or size != files[name][0]:
            raise ValueError(f"frozen resource inventory mismatch: {name}")

    full = hashlib.sha256()
    total = 0
    for name, (size, digest) in parts.items():
        sha256 = hashlib.sha256()
        actual_size = 0
        with _resource_file(root, name).open("rb") as chunk:
            while block := chunk.read(resource_chunks.BUFFER_SIZE):
                actual_size += len(block)
                sha256.update(block)
                full.update(block)
        if (actual_size, sha256.hexdigest()) != (size, digest):
            raise ValueError(f"official APK chunk inventory mismatch: {name}")
        total += actual_size
    if (total, full.hexdigest()) != expected_apk:
        raise ValueError("ordered official APK chunks do not match the fixed official APK identity")
    return root / manifest_name


def _output_directory(resource_root: Path, output: Path, label: str) -> Path:
    directory = output.resolve()
    if directory.is_relative_to(resource_root) or resource_root.is_relative_to(directory):
        raise ValueError(f"{label} must not overlap the resource checkout: {output}")
    return directory


def _prepare_inputs(resource_root: Path, cache_root: Path, *,
                    expected_apk: tuple[int, str] = inputs.APK_IDENTITY,
                    expected_inventory_sha256: str = inputs.INVENTORY_SHA256) -> Path:
    resource_root = resource_root.resolve(strict=True)
    cache_root = _output_directory(resource_root, cache_root, "APK cache")
    manifest = _verify_inventory(resource_root, expected_apk, expected_inventory_sha256)
    apk = cache_root / inputs.APK_NAME
    if apk.is_symlink():
        raise ValueError(f"refusing a redirected APK cache file: {apk}")
    if apk.is_file() and apk.stat().st_size == expected_apk[0] and build.hash_file(apk)[:2] == expected_apk:
        return apk
    cache_root.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".official-apk-", dir=cache_root) as directory:
        pending = Path(directory) / inputs.APK_NAME
        resource_chunks.restore_file(manifest, pending)
        if build.hash_file(pending)[:2] != expected_apk:
            raise ValueError("restored official APK identity differs from the fixed input")
        os.replace(pending, apk)
    return apk


def _read_reference_bundle(bundle: Path, digest: str, modules: list[str]) -> dict[str, bytes]:
    from .resource_reader import load_environment, script_from_value

    raw = bundle.read_bytes()
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError(f"test reference must come from the fixed original Lua bundle: {bundle}")
    required = {name + ".lua" for name in modules}
    selected = {}
    for obj in load_environment(raw).objects:
        if obj.type.name != "TextAsset":
            continue
        asset = obj.read()
        name = asset.m_Name
        if name in required:
            payload = _host_lua(script_from_value(asset.m_Script))
            if selected.setdefault(name, payload) != payload:
                raise ValueError(f"conflicting original Lua TextAsset: {name}")
    if missing := sorted(required - selected.keys()):
        raise ValueError("missing original Lua TextAssets: " + ", ".join(missing))
    return selected


def _reference_output(resource_root: Path, output: Path) -> Path:
    directory = _output_directory(resource_root, output, "reference output")
    for module in (*LUA_CONSUMERS, *LUA_TABLES):
        target = directory / (module + ".lua")
        if target.is_symlink() or target.resolve() != target:
            raise ValueError(f"redirected reference output file: {target}")
    return directory


def _prepare_reference(stage: Path, output: Path) -> int:
    from .patch_packed_login import ORIGINAL_SHA256

    output = _reference_output(stage.parent.resolve(strict=True), output)
    selected = _read_reference_bundle(stage / inputs.LOGIN_BUNDLE, ORIGINAL_SHA256, LUA_CONSUMERS)
    selected.update(_read_reference_bundle(stage / LUA_CONFIG_BUNDLE, LUA_CONFIG_SHA256, LUA_TABLES))
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".reference-", dir=output.parent) as directory:
        for name, payload in selected.items():
            pending = Path(directory) / name
            pending.write_bytes(payload)
            os.replace(pending, output / name)
    return len(selected)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--resource-root", type=Path, default=inputs.resource_root())
    parser.add_argument("--cache-root", type=Path, default=inputs.CACHE_ROOT)
    args = parser.parse_args()
    try:
        resource_root = args.resource_root.resolve(strict=True)
        _reference_output(resource_root, inputs.REFERENCE_ROOT)
        apk = _prepare_inputs(resource_root, args.cache_root)
        count = _prepare_reference(resource_root / inputs.FROZEN_STAGE, inputs.REFERENCE_ROOT)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(f"Verified fixed resources: {args.resource_root}")
    print(f"Official APK: {apk}")
    print(f"Original Lua references: {inputs.REFERENCE_ROOT} ({count} files)")


if __name__ == "__main__":
    main()
