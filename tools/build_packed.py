"""Prepare frozen PlayerAssets and assemble an unsigned APK on the original startup path."""

from __future__ import annotations

import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import zipfile

if __package__:
    from . import build, package_apk as apk
else:
    import build
    import package_apk as apk


ASSETS = "assets/PlayerAssets/"
PACK_ASSET = ASSETS + "playerassets.assets"
RUNTIME_ASSET = "assets/standalone.lua"
RUNTIME_OFFSET = 128
UNITYFS_OFFSET = 32
UNITYFS = b"UnityFS\x00"
STUB_SIZE = 193
FROZEN_VERSIONS_MD5 = "7f339db6e8889d6f27d2eaaebeb78596"
HASH = re.compile(r"[0-9a-f]{32}\Z")
CATEGORIES = {"Arts", "Data", "Other", "Video"}
DEFAULT_OUTPUT = build.ROOT / ".local/packed-build"


def md5_bytes(data: bytes) -> str:
    return hashlib.md5(data, usedforsecurity=False).hexdigest()


def extend_offsets(config: bytes, original_size: int, additions: dict[str, int]) -> tuple[bytes, int]:
    value = build.read_json(config)
    if (not isinstance(value, dict) or value.get("packed") is not True or value.get("splitMode") != 1
            or value.get("dataPath") != "PlayerAssets" or not isinstance(value.get("data"), list)):
        raise ValueError("expected original packed PlayerAssets configuration")
    existing = set()
    for row in value["data"]:
        if not isinstance(row, dict) or set(row) != {"key", "offset"}:
            raise ValueError("invalid original packed offset entry")
        key, offset = row["key"], row["offset"]
        if not isinstance(key, str) or not HASH.fullmatch(key):
            raise ValueError("invalid original packed key")
        if type(offset) is not int or (offset != 0 and not UNITYFS_OFFSET <= offset <= original_size - len(UNITYFS)):
            raise ValueError(f"original packed offset is out of range for {key}")
        if key in existing or key in additions:
            raise ValueError(f"duplicate packed key: {key}")
        existing.add(key)
    cursor = original_size
    for key, size in sorted(additions.items()):
        if not HASH.fullmatch(key) or type(size) is not int or size < UNITYFS_OFFSET + len(UNITYFS):
            raise ValueError(f"invalid appended bundle: {key}")
        offset = cursor + UNITYFS_OFFSET
        cursor += size
        apk.check_zip32(cursor)
        value["data"].append({"key": key, "offset": offset})
    value["updatable"] = False
    return build.json_bytes(value), cursor


def copy_payload(source, output, expected_size: int, expected_md5: str | None, *, unityfs: bool = False) -> dict:
    sha = hashlib.sha256()
    md5 = hashlib.md5(usedforsecurity=False)
    size = 0
    while block := source.read(apk.CHUNK):
        if unityfs and size == 0 and block[UNITYFS_OFFSET:UNITYFS_OFFSET + len(UNITYFS)] != UNITYFS:
            raise ValueError("invalid UnityFS signature at bundle offset 32")
        size += len(block)
        if size > expected_size:
            raise ValueError("payload exceeds its expected size")
        sha.update(block)
        md5.update(block)
        output.write(block)
    if size != expected_size or (expected_md5 is not None and md5.hexdigest() != expected_md5):
        raise ValueError("payload size or MD5 mismatch")
    return {"size": size, "sha256": sha.hexdigest(), "md5": md5.hexdigest()}


def login_stub(runtime_size: int) -> bytes:
    if not 0 < runtime_size <= apk.ZIP32_MAX - RUNTIME_OFFSET:
        raise ValueError("invalid APK Lua runtime size")
    # Android's standard I/O is binary. Read only the prefix and this chunk.
    count = RUNTIME_OFFSET + runtime_size
    source = f"load(io.open(Application.dataPath):read({count}):sub({RUNTIME_OFFSET + 1}))()".encode("ascii")
    if len(source) > STUB_SIZE:
        raise ValueError("APK Lua loader exceeds the original TextAsset slot")
    return source.ljust(STUB_SIZE, b" ")


def runtime_extra() -> bytes:
    length = RUNTIME_OFFSET - apk.LOCAL.size - len(RUNTIME_ASSET.encode("ascii"))
    # The Android alignment field records the alignment to reapply at signing.
    return struct.pack("<HHH", 0xD935, length - 4, RUNTIME_OFFSET) + bytes(length - 6)


@contextmanager
def atomic_output(path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False, prefix=f".{path.name}-") as stream:
        scratch = Path(stream.name)
        try:
            yield stream
            stream.close()
            os.replace(scratch, path)
        finally:
            stream.close()
            scratch.unlink(missing_ok=True)


def verify_runtime_entry(path: Path, runtime: bytes) -> int:
    with path.open("rb") as raw, zipfile.ZipFile(raw) as archive:
        entry = archive.getinfo(RUNTIME_ASSET)
        if entry.header_offset != 0 or entry.compress_type != apk.STORED:
            raise ValueError("standalone Lua must be the first local ZIP entry and STORED")
        if archive.namelist().count(RUNTIME_ASSET) != 1:
            raise ValueError("standalone Lua has duplicate ZIP entries")
        raw.seek(entry.header_offset)
        header = apk.LOCAL.unpack(raw.read(apk.LOCAL.size))
        name_length, extra_length = header[-2:]
        offset = entry.header_offset + apk.LOCAL.size + name_length + extra_length
        if (header[0] != b"PK\x03\x04" or header[3] != apk.STORED or header[6] != entry.CRC
                or offset != RUNTIME_OFFSET or entry.file_size != len(runtime) or archive.read(entry) != runtime):
            raise ValueError("standalone Lua raw location, length or payload mismatch")
        return offset


def write_packed_zip(source: Path, output: Path, runtime: bytes, replacements: dict, additions: dict,
                     removals: set[str]) -> dict[str, str]:
    all_inputs = [source, *(item for item in [*replacements.values(), *additions.values()] if isinstance(item, Path))]
    if any(apk.same_file(output, item) for item in all_inputs):
        raise ValueError("output APK aliases an input")
    payload_sha256 = {}
    with source.open("rb") as raw, zipfile.ZipFile(raw) as archive:
        names = archive.namelist()
        name_set = set(names)
        if len(names) != len(name_set):
            raise ValueError("duplicate source APK path")
        if (name_set & additions.keys() or RUNTIME_ASSET in name_set or RUNTIME_ASSET in additions
                or not replacements.keys() <= name_set or removals & replacements.keys()):
            raise ValueError("APK replacement/addition/removal paths conflict")
        for name in [*names, *additions]:
            apk.validate_name(name)
        with atomic_output(output) as sink:
            first = apk.new_zipinfo(RUNTIME_ASSET, 0)
            payload_sha256[RUNTIME_ASSET] = apk.write_payload(sink, first, runtime_extra(), runtime)
            entries = [first]
            for original in archive.infolist():
                name = original.filename
                if name in removals or apk.old_signature(name) or (name == PACK_ASSET and name in replacements):
                    continue
                info = apk.unchanged_info(original, sink.tell())
                extra = apk.existing_local_extra(raw, original)
                if name in replacements:
                    payload_sha256[name] = apk.write_payload(sink, info, extra, replacements[name])
                else:
                    local = apk.local_record(info, extra)
                    apk.check_zip32(sink.tell() + len(local) + info.compress_size)
                    sink.write(local)
                    apk.copy_compressed(raw, sink, info.compress_size)
                entries.append(info)
            for name, payload in sorted(additions.items()):
                info = apk.new_zipinfo(name, sink.tell())
                payload_sha256[name] = apk.write_payload(sink, info, b"", payload)
                entries.append(info)
            if PACK_ASSET in replacements:
                # Keep the original runtime and ordinary assets before the large STORED volume.
                original = archive.getinfo(PACK_ASSET)
                info = apk.unchanged_info(original, sink.tell())
                extra = apk.existing_local_extra(raw, original)
                payload_sha256[PACK_ASSET] = apk.write_payload(sink, info, extra, replacements[PACK_ASSET])
                entries.append(info)
            central = sink.tell()
            for info in entries:
                sink.write(apk.central_record(info))
            sink.write(apk.end_record(len(entries), sink.tell() - central, central, archive.comment))
    return payload_sha256


def physical_layout(raw, archive: zipfile.ZipFile, retained: set[str]) -> dict:
    positions = {}
    for name in retained | {PACK_ASSET}:
        apk.existing_local_extra(raw, archive.getinfo(name))
        positions[name] = raw.tell()
    return {
        "packedVolumeDataOffset": positions[PACK_ASSET],
        "maxRetainedRuntimeDataOffset": max(positions[name] for name in retained),
    }


def stage_file(root: Path, rows: dict, name: str) -> bytes:
    path = build.input_path(root / name, "staged resource", within=root)
    content = path.read_bytes()
    if (len(content), md5_bytes(content)) != rows[name]:
        raise ValueError(f"staged resource size or MD5 mismatch: {name}")
    return content


def old_tool(code: str, *arguments: str) -> str:
    result = subprocess.run([sys.executable, "-B", "-c", code, *arguments], cwd=build.OFFLINE,
                            check=False, capture_output=True, encoding="utf-8", errors="replace",
                            env={**os.environ, "PYTHONIOENCODING": "utf-8"})
    if result.returncode:
        raise ValueError(f"old workspace asset tool failed: {result.stderr.strip() or result.stdout.strip()}")
    return result.stdout


CATALOG_QUERY = """
from pathlib import Path
from tools.resource_mirror import read_catalog_bytes
import json, sys
root = Path(sys.argv[1])
rows = {}
for name in sys.argv[2:]:
    for item in read_catalog_bytes((root / name).read_bytes(), name.split('_')[0]).bundles:
        if item.hash in rows and rows[item.hash] != item.size:
            raise ValueError(f'different bundle sizes for {item.hash}')
        rows[item.hash] = item.size
print(json.dumps(rows))
"""


LEGACY_PATCH = """
import sys
from pathlib import Path
from tools.original_lua_bundle import patch_login_bundle
from tools.lz4opt import fit_to_size
source, output, stub = map(Path, sys.argv[1:])
patch_login_bundle(source.read_bytes(), stub.read_bytes(), output=output, compressor=fit_to_size)
"""


VERIFY_STUB = """
import sys
from pathlib import Path
from tools.lua_bundle import _find_text_asset, _script_hashes, load_environment, script_from_value
original, revised, stub = map(Path, sys.argv[1:])
source, target = [load_environment(path.read_bytes()) for path in (original, revised)]
name = 'LoginScriptList.lua'
if script_from_value(_find_text_asset(target, name)[1].m_Script) != stub.read_bytes():
    raise ValueError('patched LoginScriptList does not match the generated stub')
if _script_hashes(source, excluded={name}) != _script_hashes(target, excluded={name}):
    raise ValueError('patched bundle changed another Lua asset')
if source.file.dataflags != target.file.dataflags:
    raise ValueError('patched bundle changed UnityFS data flags')
"""


def catalog_files(version_bytes: bytes) -> dict[str, tuple[int, str]]:
    version = build.read_json(version_bytes)
    entries = {}
    names = set()
    for row in version["data"]:
        name, digest, size = row["name"], row["hash"], row["size"]
        if name not in CATEGORIES or name in names or not HASH.fullmatch(digest) or type(size) is not int or size < 1:
            raise ValueError("invalid category in PlayerAssets versions.json")
        names.add(name)
        entries[f"{name.lower()}_{digest}.json"] = (size, digest)
    if names != CATEGORIES:
        raise ValueError("PlayerAssets versions.json must have the four original categories")
    return entries


def pack_contents(source: zipfile.ZipFile, path: Path, original_md5: str, stage_root: Path,
                  staged: dict, sizes: dict, patched: Path) -> tuple[dict, list[dict]]:
    sha = hashlib.sha256()

    class PackWriter:
        def __init__(self, stream):
            self.stream = stream

        def write(self, block: bytes) -> None:
            self.stream.write(block)
            sha.update(block)

    resource_inventory = []
    stub_key = Path(build.STUB_RESOURCE).stem
    with atomic_output(path) as stream:
        output = PackWriter(stream)
        original_size = source.getinfo(PACK_ASSET).file_size
        with source.open(PACK_ASSET) as official:
            prefix = copy_payload(official, output, original_size, original_md5, unityfs=True)
        for key, size in sorted(sizes.items()):
            name = f"Bundles/{key}.bundle"
            original_size, original_md5 = staged[name]
            bundle_path = patched if key == stub_key else build.input_path(stage_root / name, name, within=stage_root)
            offset = stream.tell() + UNITYFS_OFFSET
            try:
                with bundle_path.open("rb") as raw:
                    payload = copy_payload(raw, output, size, None if key == stub_key else original_md5, unityfs=True)
            except ValueError as error:
                raise ValueError(f"{name}: {error}") from error
            resource_inventory.append({"key": key, "offset": offset, "originalSize": original_size,
                                       "originalMd5": original_md5, "override": key == stub_key, **payload})
        result = {"size": stream.tell(), "sha256": sha.hexdigest(), "originalPrefix": prefix}
    return result, resource_inventory


def prepare(source_path: Path, stage_root: Path, output_dir: Path, runtime: bytes,
            patched_bundle: Path | None, write_apk: bool) -> dict:
    identity = build.PRODUCTION_IDENTITY
    stamp = build.source_stamp(source_path)
    measured = build.hash_file(source_path)[:2]
    if measured != (identity.source_bytes, identity.source_sha256):
        raise ValueError("source APK size or SHA-256 does not match the fixed official input")
    build.check_source_stamp(source_path, stamp)

    stage_manifest = build.input_path(stage_root / build.STAGE_MANIFEST, "staged manifest", within=stage_root)
    stage_bytes = stage_manifest.read_bytes()
    rows = build.stage_rows(stage_bytes)
    versions_name = "Bundles/versions.json"
    frozen_bytes = stage_file(stage_root, rows, versions_name)
    if md5_bytes(frozen_bytes) != FROZEN_VERSIONS_MD5:
        raise ValueError("staged versions.json differs from the fixed frozen input")
    frozen_catalogs = catalog_files(frozen_bytes)
    additions = {}
    for name, expected in frozen_catalogs.items():
        contents = stage_file(stage_root, rows, f"Bundles/{name}")
        if (len(contents), md5_bytes(contents)) != expected:
            raise ValueError(f"frozen category differs from versions.json: {name}")
        additions[ASSETS + name] = contents
    catalog_sizes = json.loads(old_tool(CATALOG_QUERY, str(stage_root / "Bundles"), *frozen_catalogs))
    for name in frozen_catalogs:
        if stage_file(stage_root, rows, f"Bundles/{name}") != additions[ASSETS + name]:
            raise ValueError(f"staged catalog changed during parsing: {name}")

    with source_path.open("rb") as source_raw, zipfile.ZipFile(source_raw) as source:
        config = source.read(apk.PLAYERASSETS)
        config_value = build.read_json(config)
        if (len(config_value["data"]) != 12872 or source.getinfo(PACK_ASSET).compress_type != apk.STORED):
            raise ValueError("source APK does not have the expected original packed layout")
        original_keys = {row["key"] for row in config_value["data"]}
        required = {key: size for key, size in catalog_sizes.items() if key not in original_keys}
        staged = {name: row for name, row in rows.items() if name.startswith("Bundles/") and name.endswith(".bundle")}
        expected_stage = {f"Bundles/{key}.bundle": (size, key) for key, size in required.items()}
        if len(catalog_sizes) != 13058 or len(required) != 7523 or staged != expected_stage:
            raise ValueError("staged bundles do not exactly cover the frozen catalog outside original PlayerAssets")
        videos = {row["key"] for row in config_value["data"] if row["offset"] == 0}
        if len(videos) != 4:
            raise ValueError("wrong number of independent original APK videos")
        for key in videos:
            info = source.getinfo(ASSETS + key + ".bundle")
            with source.open(info) as raw:
                header = raw.read(12)
            if header[4:8] != b"ftyp" or info.file_size != catalog_sizes.get(key) or info.compress_type != apk.STORED:
                raise ValueError(f"original video does not match frozen catalog: {key}")

        stub_key = Path(build.STUB_RESOURCE).stem
        official_lua = build.input_path(stage_root / build.STUB_RESOURCE, "original frozen Lua bundle", within=stage_root)
        lua_size, _, lua_md5, _ = build.hash_file(official_lua, with_md5_crc=True)
        if lua_size != required[stub_key] or lua_md5 != stub_key:
            raise ValueError("original frozen Lua bundle failed size or MD5 verification")
        with tempfile.TemporaryDirectory(dir=output_dir) as scratch:
            stub_path = Path(scratch) / "login-stub.lua"
            stub_path.write_bytes(login_stub(len(runtime)))
            if patched_bundle is None:
                patched_bundle = Path(scratch) / "packed-lua.bundle"
                try:
                    old_tool(LEGACY_PATCH, str(official_lua), str(patched_bundle), str(stub_path))
                except ValueError as original_error:
                    try:
                        if __package__:
                            from .patch_packed_login import patch_packed_login
                        else:
                            from patch_packed_login import patch_packed_login
                    except ModuleNotFoundError:
                        raise original_error from None
                    patch_packed_login(official_lua.read_bytes(), stub_path.read_bytes().rstrip(b" "), output=patched_bundle)
            old_tool(VERIFY_STUB, str(official_lua), str(patched_bundle), str(stub_path))
            required[stub_key] = patched_bundle.stat().st_size
            original_size = source.getinfo(PACK_ASSET).file_size
            original_expected, original_md5 = rows["PlayerAssets/playerassets.assets"]
            if original_size != original_expected:
                raise ValueError("source APK original pack size differs from the staged manifest")
            index, expected_pack_size = extend_offsets(config, original_size, required)
            pack_path = output_dir / "playerassets.assets"
            pack, resource_inventory = pack_contents(source, pack_path, original_md5, stage_root, staged, required, patched_bundle)
        if pack["size"] != expected_pack_size:
            raise ValueError("packed output size differs from offset table")
        with atomic_output(output_dir / "playerassets.json") as index_output:
            index_output.write(index)

        inventory = {
            "officialApk": {"size": measured[0], "sha256": measured[1]},
            "frozenVersions": build.read_json(frozen_bytes),
            "stagingManifestSha256": build.descriptor(stage_bytes)["sha256"],
            "standaloneLua": {"apkPath": RUNTIME_ASSET, "apkOffset": RUNTIME_OFFSET, **build.descriptor(runtime)},
            "packedIndex": build.descriptor(index),
            "packedVolume": {"path": str(pack_path), **pack},
            "independentVideos": sorted(videos),
            "resources": resource_inventory,
        }
        if write_apk:
            original_manifest = source.read(apk.MANIFEST)
            original_package = apk.BinaryManifest(original_manifest).package_name()
            old_versions = source.read(ASSETS + "versions.json")
            removals = {ASSETS + name for name in catalog_files(old_versions)} - additions.keys()
            replacements = {
                apk.MANIFEST: apk.rewrite_manifest(original_manifest, build.PACKAGE, build.LABEL,
                                                   remove_permissions={"android.permission.INTERNET"}),
                apk.RESOURCE_TABLE: apk.rewrite_resource_table(source.read(apk.RESOURCE_TABLE), original_package, build.PACKAGE),
                apk.PLAYERASSETS: index,
                ASSETS + "versions.json": frozen_bytes,
                PACK_ASSET: pack_path,
            }
            for name in additions.keys() & set(source.namelist()):
                replacements[name] = additions.pop(name)
            stock = {name for name in source.namelist() if name.startswith("lib/") and name.endswith(".so")}
            if len(stock) != identity.original_native_files or {name for name in source.namelist()
                                                                 if re.fullmatch(r"classes[0-9]*\.dex", name)} != build.ORIGINAL_DEX:
                raise ValueError("source APK does not have the six fixed DEX files and 38 native libraries")
            stock.update(build.ORIGINAL_DEX | {build.SDK_CONFIG} | {ASSETS + key + ".bundle" for key in videos})
            before = build.compressed_digests(source_raw, source, stock)
            unsigned = output_dir / "starfall-packed-unsigned.apk"
            payloads = write_packed_zip(source_path, unsigned, runtime, replacements, additions, removals)
            verify_runtime_entry(unsigned, runtime)
            with unsigned.open("rb") as assembled_raw, zipfile.ZipFile(assembled_raw) as assembled:
                if before != build.compressed_digests(assembled_raw, assembled, stock) or payloads[PACK_ASSET] != pack["sha256"]:
                    raise ValueError("bytes written to APK do not match the original or prepared payloads")
                if assembled.getinfo(PACK_ASSET).compress_type != apk.STORED:
                    raise ValueError("expanded pack is not STORED in the APK")
                inventory["apkPhysicalLayout"] = {
                    "packedVolumeWrittenAfterOrdinaryEntries": True,
                    "official": physical_layout(source_raw, source, stock),
                    "unsigned": physical_layout(assembled_raw, assembled, stock),
                }
            archive_size = unsigned.stat().st_size
            inventory["unsignedApk"] = {"path": str(unsigned), "size": archive_size,
                                        "zip32HeadroomBytes": apk.ZIP32_MAX_ARCHIVE_SIZE - archive_size}
            inventory["preservedCompressedSha256"] = before
            inventory["apkPayloadSha256"] = payloads
        build.check_source_stamp(source_path, stamp)
        return inventory


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group(required=True)
    modes.add_argument("--prepare", action="store_true", help="write validated expanded resource volume and index")
    modes.add_argument("--build", action="store_true", help="prepare resources and write the unsigned APK")
    modes.add_argument("--emit-stub", action="store_true", help="write only the 193-byte login TextAsset")
    modes.add_argument("--verify-apk", type=Path, help="verify raw runtime location after zipalign and signing")
    parser.add_argument("--runtime-source-file", type=Path, required=True)
    parser.add_argument("--source", type=Path, default=build.PRODUCTION_INPUTS.source)
    parser.add_argument("--stage-root", type=Path, default=build.PRODUCTION_INPUTS.stage_root)
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--patched-lua-bundle", type=Path)
    args = parser.parse_args()
    try:
        runtime = args.runtime_source_file.read_bytes()
        if not runtime or b"\x00" in runtime or runtime.startswith(b"\xef\xbb\xbf"):
            raise ValueError("runtime source must be nonempty UTF-8 Lua text without a BOM or NUL")
        runtime.decode("utf-8")
        if args.verify_apk:
            offset = verify_runtime_entry(args.verify_apk, runtime)
            print(f"Verified {RUNTIME_ASSET} at byte {offset} with {len(runtime)} bytes")
            return
        output_dir = args.output_dir.resolve()
        output_dir.mkdir(parents=True, exist_ok=True)
        if args.emit_stub:
            path = output_dir / "login-stub.lua"
            if apk.same_file(path, args.runtime_source_file):
                raise ValueError("stub output aliases the runtime source")
            with atomic_output(path) as output:
                output.write(login_stub(len(runtime)))
            print(f"Wrote {path} ({STUB_SIZE} bytes)")
            return
        patched = args.patched_lua_bundle.resolve(strict=True) if args.patched_lua_bundle else None
        output_paths = [output_dir / name for name in ("playerassets.assets", "playerassets.json", "inventory.json",
                                                       "starfall-packed-unsigned.apk")]
        inputs = [args.runtime_source_file, args.source, *(path for path in [patched] if path is not None)]
        if any(apk.same_file(output, item) for output in output_paths for item in inputs):
            raise ValueError("a packed build output aliases an input file")
        stage_root = args.stage_root.resolve(strict=True)
        if any(path.resolve().is_relative_to(stage_root) for path in output_paths):
            raise ValueError("packed build outputs must be outside the staged source tree")
        inventory = prepare(args.source.resolve(strict=True), stage_root, output_dir, runtime, patched, args.build)
        with atomic_output(output_dir / "inventory.json") as output:
            output.write(build.json_bytes(inventory) + b"\n")
        print(f"Prepared {len(inventory['resources'])} bundles, {inventory['packedVolume']['size']} packed bytes in {output_dir}")
        if args.build:
            print(f"Unsigned APK: {inventory['unsignedApk']['path']} ({inventory['unsignedApk']['size']} bytes)")
    except (KeyError, TypeError, ValueError, OSError, zipfile.BadZipFile) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
