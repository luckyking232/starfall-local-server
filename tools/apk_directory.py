"""Export true APK files and restore the original ZIP32 container byte for byte."""

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import stat
import struct
import sys
import tempfile
import unicodedata
import zipfile
import zlib

from . import package_apk as zip_format, project_inputs, resource_chunks


FORMAT = "apk-directory-v1"
MANIFEST_NAME = "manifest.json"
PLAYER_ASSETS = "assets/PlayerAssets/"
VOLUME = PLAYER_ASSETS + "playerassets.assets"
PREFIX_SIZE = 32
MIN_BUNDLE = PREFIX_SIZE + 12 + 2 + 8  # UnityFS magic, version, two C strings and archive size.
BUFFER_SIZE = resource_chunks.BUFFER_SIZE
FILE_LIMIT = 100 * 1024**2 - 1
MAX_MANIFEST = 16 * 1024**2
MAX_METADATA = 16 * 1024**2
MAX_GAP = 65535
MAX_FILES = 100_000
SHA256 = re.compile(r"[0-9a-f]{64}")
MD5 = re.compile(r"[0-9a-f]{32}")
METADATA = {
    "localHeaders": "metadata/local-header-records.bin",
    "tail": "metadata/signing-and-central-directory.bin",
}
PROFILE = {"level": 9, "wbits": -15, "memLevel": 8, "strategy": zlib.Z_DEFAULT_STRATEGY}
EOCD = struct.Struct("<4s4H2IH")
ZIP_FIELDS = ("path", "flags", "method", "crc32", "compressedSize", "size", "headerOffset")


def asset_input(relative: str) -> bool:
    """Identify logical APK inputs assigned to the separate asset tree."""
    return relative.startswith(("apk/assets/", "bundles/"))


def relative_parts(value: object) -> list[str]:
    """Validate paths that will also be materialized on case-insensitive filesystems."""
    if not isinstance(value, str) or not value or len(value) > 4096:
        raise ValueError(f"invalid relative path: {value!r}")
    parts = value.split("/")
    if len(parts) > 64:
        raise ValueError(f"relative path exceeds the nesting limit: {value!r}")
    for part in parts:
        try:
            size = len(part.encode("utf-8"))
        except UnicodeError as error:
            raise ValueError(f"invalid relative path: {value!r}") from error
        if (not 1 <= size <= 255 or part.endswith((" ", "."))
                or part != unicodedata.normalize("NFC", part)
                or resource_chunks.INVALID_FILENAME_CHARACTERS.search(part)
                or resource_chunks.WINDOWS_DEVICE_NAME.fullmatch(part.partition(".")[0].rstrip(" "))):
            raise ValueError(f"invalid relative path: {value!r}")
    return parts


def _check_paths(paths) -> None:
    prefixes, leaves = {}, set()
    for path in paths:
        parts = relative_parts(path)
        if path.casefold() in leaves:
            raise ValueError(f"duplicate path or case alias: {path}")
        leaves.add(path.casefold())
        for index in range(1, len(parts) + 1):
            prefix = "/".join(parts[:index])
            if prefixes.setdefault(prefix.casefold(), prefix) != prefix:
                raise ValueError(f"case alias in path: {path}")
    for path in prefixes.values():
        if path.rpartition("/")[0].casefold() in leaves:
            raise ValueError(f"file also used as a directory path: {path}")


def _reject_redirect(path: Path, info: os.stat_result) -> None:
    if (stat.S_ISLNK(info.st_mode)
            or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT):
        raise ValueError(f"redirected path (symlink or junction): {path}")


def checked_path(path: Path) -> Path:
    """Reject redirects, then resolve the deepest existing component before appending any new suffix."""
    path = path.absolute()
    if ".." in path.parts:
        raise ValueError(f"upward component in path: {path}")
    existing = None
    for component in (*reversed(path.parents), path):
        try:
            info = component.lstat()
        except (FileNotFoundError, NotADirectoryError):
            break
        _reject_redirect(component, info)
        existing = component
        if not stat.S_ISDIR(info.st_mode):
            break
    if existing is None:
        return path
    return existing.resolve(strict=True).joinpath(*path.relative_to(existing).parts)


def _contains_identity(ancestor: Path, path: Path) -> bool:
    try:
        identity = ancestor.lstat()
    except (FileNotFoundError, NotADirectoryError):
        return False
    for candidate in (path, *path.parents):
        try:
            if os.path.samestat(identity, candidate.lstat()):
                return True
        except (FileNotFoundError, NotADirectoryError):
            continue
    return False


def separate_output(input_path: Path, output: Path, label: str) -> Path:
    """Keep an output disjoint from an already checked input, including filesystem aliases."""
    try:
        path = checked_path(output)
    except ValueError as error:
        raise ValueError(f"{label}: {error}") from error
    # Distinct canonical strings can still name the same directory, for example
    # with a Windows device prefix or a case-insensitive Windows drive in WSL.
    if (path.is_relative_to(input_path) or input_path.is_relative_to(path)
            or _contains_identity(path, input_path) or _contains_identity(input_path, path)):
        raise ValueError(f"{label} must not overlap the input: {output}")
    return path


def _regular(path: Path) -> os.stat_result:
    try:
        info = path.lstat()
    except FileNotFoundError as error:
        raise ValueError(f"missing input file: {path}") from error
    _reject_redirect(path, info)
    if not stat.S_ISREG(info.st_mode):
        raise ValueError(f"input must be a regular file: {path}")
    return info


def verify_tree(root: Path, expected: set[str], *, label: str = "input") -> None:
    """Check the physical file set without following directory redirects or extra trees."""
    root = checked_path(root)
    directories = {parent.as_posix() for name in expected
                   for parent in Path(name).parents if parent != Path(".")}
    remaining = expected.copy()
    stack = [root]
    while stack:
        directory = stack.pop()
        try:
            with os.scandir(directory) as children:
                for child in children:
                    path = Path(child.path)
                    relative = path.relative_to(root).as_posix()
                    info = child.stat(follow_symlinks=False)
                    _reject_redirect(path, info)
                    if stat.S_ISDIR(info.st_mode) and relative in directories:
                        stack.append(path)
                    elif stat.S_ISREG(info.st_mode) and relative in remaining:
                        remaining.remove(relative)
                    else:
                        raise ValueError(f"unlisted or invalid {label} path: {relative}")
        except FileNotFoundError as error:
            raise ValueError(f"missing {label} directory: {directory}") from error
    if remaining:
        raise ValueError(f"missing {label} file: {min(remaining)}")


def _integer(value: object, label: str, low: int = 0, high: int = zip_format.ZIP32_MAX) -> int:
    if type(value) is not int or not low <= value <= high:
        raise ValueError(f"{label} must be an integer between {low} and {high}")
    return value


def _digest(value: object, label: str, pattern: re.Pattern = SHA256) -> str:
    if not isinstance(value, str) or not pattern.fullmatch(value):
        raise ValueError(f"invalid digest for {label}")
    return value


def _object(value, label):
    if not isinstance(value, dict):
        raise ValueError(f"{label} must be an object")
    return value


def _rows(value, label, maximum, *, minimum=0):
    if not isinstance(value, list) or not minimum <= len(value) <= maximum:
        raise ValueError(f"invalid {label} count")
    for row in value:
        _object(row, f"{label} row")
    return value


def _json(data: bytes):
    try:
        return json.loads(data, object_pairs_hook=zip_format.unique_object,
                          parse_constant=zip_format.reject_json_constant)
    except (UnicodeError, RecursionError, ValueError) as error:
        raise ValueError(f"invalid JSON: {error}") from error


def _identity(value: dict) -> tuple[int, str]:
    return (_integer(value.get("size"), "source size", EOCD.size, zip_format.ZIP32_MAX_ARCHIVE_SIZE),
            _digest(value.get("sha256"), "source SHA-256"))


def _check_identity(actual: tuple[int, str], expected: tuple[int, str] | None) -> None:
    if expected is not None and actual != expected:
        raise ValueError(f"source does not match the expected APK identity: {actual[0]} bytes, SHA-256 {actual[1]}")


def _bundle_path(key: str) -> str:
    return f"bundles/{key[:2]}/{key}.bundle"


def _video_path(key: str) -> str:
    return f"{PLAYER_ASSETS}{key}.bundle"


def _verify_mapping(row: dict) -> str:
    for field in ("catalogName", "category"):
        name = row.get(field)
        if not isinstance(name, str) or not name or len(name) > 4096:
            raise ValueError(f"invalid bundle {field}")
    return _digest(row.get("md5"), "bundle MD5", MD5)


def _bundle_inputs(value, entries: dict, source_size: int) -> dict:
    if VOLUME not in entries:
        if value is not None:
            raise ValueError("bundle volume mapping has no ZIP entry")
        return {}
    value = _object(value, "bundle volume")
    volume = entries[VOLUME]
    if (value.get("path") != VOLUME or type(value.get("prefixBytes")) is not int
            or value["prefixBytes"] != PREFIX_SIZE or volume["method"] != zipfile.ZIP_STORED):
        raise ValueError("invalid stored bundle volume layout")
    bundles = _rows(value.get("bundles"), "bundles", min(MAX_FILES, volume["size"] // MIN_BUNDLE), minimum=1)
    expected = {}
    cursor = 0
    for row in bundles:
        key = _verify_mapping(row)
        if row.get("path") != _bundle_path(key) or row["path"] in expected:
            raise ValueError("invalid or duplicate bundle path")
        size = _integer(row.get("size"), "bundle size", MIN_BUNDLE, min(FILE_LIMIT, volume["size"] - cursor))
        if (_integer(row.get("volumeOffset"), "bundle volume offset", high=source_size) != cursor
                or _integer(row.get("unityHeaderOffset"), "Unity header offset", high=source_size) != cursor + PREFIX_SIZE):
            raise ValueError("invalid bundle offset sequence")
        expected[row["path"]] = size, _digest(row.get("sha256"), "bundle SHA-256")
        cursor += size
    if cursor != volume["size"]:
        raise ValueError("bundles do not cover the original volume")
    videos = _rows(value.get("externalVideos"), "external videos", len(entries) - 1)
    seen = set()
    for row in videos:
        key = _verify_mapping(row)
        name = _video_path(key)
        if (row.get("apkPath") != name or name not in entries or name in seen or _bundle_path(key) in expected
                or _integer(row.get("size"), "video size", 8, FILE_LIMIT) != entries[name]["size"]):
            raise ValueError("invalid external video mapping")
        seen.add(name)
    return expected


def _validate_entry(row: dict, source_size: int) -> None:
    _integer(row.get("flags"), "ZIP flags", high=0x800)
    _integer(row.get("method"), "ZIP compression method", high=zipfile.ZIP_DEFLATED)
    if row["flags"] not in (0, 0x800) or row["method"] not in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED):
        raise ValueError(f"unsupported ZIP flags or compression method: {row['path']}")
    _integer(row.get("crc32"), "ZIP CRC-32", high=0xFFFFFFFF)
    _integer(row.get("headerOffset"), "ZIP header offset", high=source_size - zip_format.LOCAL.size)
    _integer(row.get("size"), "ZIP logical size", high=source_size if row["path"] == VOLUME else FILE_LIMIT)
    _integer(row.get("compressedSize"), "ZIP compressed size", high=source_size)
    if row["method"] == zipfile.ZIP_STORED and row["size"] != row["compressedSize"]:
        raise ValueError(f"invalid stored ZIP sizes: {row['path']}")


def _file_rows(value: dict, source_size: int) -> dict[str, tuple[int, str]]:
    entries = _rows(value.get("entries"), "ZIP entries",
                    min(zip_format.ZIP32_MAX_COUNT, (source_size - EOCD.size) // (zip_format.LOCAL.size + zip_format.CENTRAL.size)),
                    minimum=1)
    expected, layout = {}, {}
    end, headers_size = 0, 0
    for entry in entries:
        name = entry.get("path")
        relative_parts(name)
        if name in layout:
            raise ValueError(f"duplicate ZIP path: {name}")
        _validate_entry(entry, source_size)
        data_offset = _integer(entry.get("dataOffset"), "ZIP data offset", high=source_size)
        gap = entry["headerOffset"] - end
        header_size = data_offset - entry["headerOffset"]
        if (not 0 <= gap <= MAX_GAP or not zip_format.LOCAL.size + 1 <= header_size <= zip_format.LOCAL.size + 2 * 65535
                or data_offset + entry["compressedSize"] > source_size - EOCD.size):
            raise ValueError(f"invalid ZIP layout or offset: {name}")
        headers_size += gap + header_size
        end = data_offset + entry["compressedSize"]
        logical = _digest(entry.get("logicalSha256"), "logical payload SHA-256")
        compressed = _digest(entry.get("compressedSha256"), "compressed payload SHA-256")
        if entry["method"] == zipfile.ZIP_STORED and logical != compressed:
            raise ValueError(f"inconsistent stored payload hashes: {name}")
        if name != VOLUME:
            expected[f"apk/{name}"] = entry["size"], logical
        layout[name] = entry
    expected.update(_bundle_inputs(value.get("bundleVolume"), layout, source_size))
    if value.get("metadata") != METADATA or headers_size > MAX_METADATA or source_size - end > MAX_METADATA:
        raise ValueError("invalid ZIP container metadata paths or size limit")

    rows = _rows(value.get("files"), "input files", min(MAX_FILES, len(expected) + len(METADATA)))
    _check_paths(row.get("path") for row in rows)
    files = {row["path"]: (_integer(row.get("size"), "input file size", high=FILE_LIMIT),
                           _digest(row.get("sha256"), "input SHA-256")) for row in rows}
    if files.keys() != expected.keys() | METADATA.values():
        raise ValueError("input paths do not match the ZIP layout and bundle mapping")
    if any(files[name] != identity for name, identity in expected.items()):
        raise ValueError("input identities do not match the ZIP layout and bundle mapping")
    if files[METADATA["localHeaders"]][0] != headers_size or files[METADATA["tail"]][0] != source_size - end:
        raise ValueError("container metadata sizes do not match the ZIP layout")
    return files


def _validate_manifest(value) -> dict[str, tuple[int, str]]:
    value = _object(value, "APK directory manifest")
    if value.get("format") != FORMAT or type(value.get("schema")) is not int or value["schema"] != 1:
        raise ValueError("invalid APK directory manifest format or schema")
    if "bundleVolume" not in value:
        raise ValueError("missing bundle volume field")
    source_size, _ = _identity(_object(value.get("source"), "source identity"))
    compression = _object(value.get("compression"), "compression profile")
    if any(type(compression.get(name)) is not int or compression[name] != expected for name, expected in PROFILE.items()):
        raise ValueError("unsupported directory Deflate compression profile")
    producer = _object(compression.get("producer"), "compression producer")
    for field in ("python", "zlibCompile", "zlibRuntime"):
        if not isinstance(producer.get(field), str) or not 1 <= len(producer[field]) <= 80:
            raise ValueError(f"invalid compression producer {field}")
    return _file_rows(value, source_size)


def _load_manifest(
    path: Path, *, expected_manifest_identity: tuple[int, str] | None = None,
) -> tuple[Path, dict, dict]:
    path = checked_path(path)
    if _regular(path).st_size > MAX_MANIFEST:
        raise ValueError("APK directory manifest exceeds the size limit")
    with path.open("rb") as stream:
        data = stream.read(MAX_MANIFEST + 1)
    if len(data) > MAX_MANIFEST:
        raise ValueError("APK directory manifest exceeds the size limit")
    if expected_manifest_identity is not None:
        identity = len(data), hashlib.sha256(data).hexdigest()
        if identity != expected_manifest_identity:
            raise ValueError(f"APK directory manifest identity mismatch: {identity[0]} bytes, SHA-256 {identity[1]}")
    value = _json(data)
    return path, value, _validate_manifest(value)


def read_manifest(manifest_path: Path, *, expected_manifest_identity: tuple[int, str] | None = None) -> dict:
    """Read and validate manifest structure without reading logical inputs."""
    return _load_manifest(manifest_path, expected_manifest_identity=expected_manifest_identity)[1]


def input_inventory(
    manifest_path: Path, *, expected_manifest_identity: tuple[int, str] | None = None,
) -> dict[str, tuple[int, str]]:
    """Return declared input identities, excluding the manifest itself."""
    return _load_manifest(manifest_path, expected_manifest_identity=expected_manifest_identity)[2]


def _read_exact(stream, length: int) -> bytes:
    data = stream.read(length)
    if len(data) != length:
        raise ValueError("unexpected end of APK or container metadata")
    return data


def _read_at(stream, offset: int, length: int) -> bytes:
    stream.seek(offset)
    return _read_exact(stream, length)


def _blocks(stream, length: int):
    while length:
        data = _read_exact(stream, min(length, BUFFER_SIZE))
        yield data
        length -= len(data)


def _central_layout(stream, base: int, end: int) -> tuple[list[dict], int]:
    # EOCD offsets describe the original archive even when the stream contains only the tail.
    search_start = max(base, end - EOCD.size - 65535)
    search = _read_at(stream, search_start - base, end - search_start)
    eocd = search.rfind(b"PK\x05\x06")
    while eocd >= 0:
        if len(search) - eocd >= EOCD.size:
            _, disk, directory_disk, count_on_disk, count, size, offset, comment = EOCD.unpack_from(search, eocd)
            if eocd + EOCD.size + comment == len(search) and offset + size == search_start + eocd:
                break
        eocd = search.rfind(b"PK\x05\x06", 0, eocd)
    else:
        raise ValueError("invalid ZIP central directory end record")
    if (disk != 0 or directory_disk != 0 or count_on_disk != count or not 1 <= count <= zip_format.ZIP32_MAX_COUNT
            or not base <= offset <= zip_format.ZIP32_MAX or not count * zip_format.CENTRAL.size <= size <= MAX_METADATA):
        raise ValueError("unsupported central directory bounds or multi-disk/ZIP64 structure")

    records = []
    stream.seek(offset - base)
    limit = offset + size - base
    for _ in range(count):
        if stream.tell() + zip_format.CENTRAL.size > limit:
            raise ValueError("truncated ZIP central directory record")
        (signature, _, _, flags, method, _, _, crc, packed, size, names, extra, comment,
         disk, _, attrs, header) = zip_format.CENTRAL.unpack(_read_exact(stream, zip_format.CENTRAL.size))
        if (signature != b"PK\x01\x02" or disk != 0 or stream.tell() + names + extra + comment > limit
                or stat.S_ISLNK(attrs >> 16)):
            raise ValueError("invalid ZIP central directory record")
        raw_name = _read_exact(stream, names)
        try:
            name = raw_name.decode("utf-8" if flags & 0x800 else "cp437")
        except UnicodeDecodeError as error:
            raise ValueError("invalid ZIP central directory filename") from error
        relative_parts(name)
        stream.seek(extra + comment, os.SEEK_CUR)
        row = dict(zip(ZIP_FIELDS, (name, flags, method, crc, packed, size, header), strict=True))
        _validate_entry(row, end)
        records.append(row)
    if stream.tell() != limit:
        raise ValueError("unexpected bytes in the ZIP central directory")
    _check_paths(row["path"] for row in records)
    return sorted(records, key=lambda row: row["headerOffset"]), offset


def _local_header(stream, offset: int, entry: dict) -> bytes:
    fixed = _read_at(stream, offset, zip_format.LOCAL.size)
    signature, _, flags, method, _, _, crc, packed, size, names, extras = zip_format.LOCAL.unpack(fixed)
    expected = (b"PK\x03\x04", *(entry[field] for field in ("flags", "method", "crc32", "compressedSize", "size")))
    encoded = entry["path"].encode("utf-8" if entry["flags"] & 0x800 else "cp437")
    if (signature, flags, method, crc, packed, size) != expected or names != len(encoded):
        raise ValueError(f"invalid ZIP local header: {entry['path']}")
    trailing = _read_exact(stream, names + extras)
    if trailing[:names] != encoded:
        raise ValueError(f"invalid ZIP local header filename: {entry['path']}")
    return fixed + trailing


def _collect_headers(stream, entries: list[dict], central_offset: int) -> tuple[bytes, int]:
    headers = bytearray()
    end = 0
    for row in entries:
        offset = row["headerOffset"]
        gap = offset - end
        if not 0 <= gap <= MAX_GAP or offset + zip_format.LOCAL.size > central_offset:
            raise ValueError(f"invalid ZIP local header offset: {row['path']}")
        header = _local_header(stream, offset, row)
        if len(headers) + len(header) + gap > MAX_METADATA:
            raise ValueError("ZIP local header metadata exceeds the size limit")
        row["dataOffset"] = offset + len(header)
        headers.extend(_read_at(stream, end, gap))
        headers.extend(header)
        end = row["dataOffset"] + row["compressedSize"]
        if end > central_offset:
            raise ValueError(f"ZIP payload overlaps the central directory: {row['path']}")
    if central_offset - end > MAX_GAP:
        raise ValueError("excessive gap between ZIP payloads and central directory")
    return bytes(headers), end


def _compressor():
    return zlib.compressobj(PROFILE["level"], zlib.DEFLATED, PROFILE["wbits"], PROFILE["memLevel"], PROFILE["strategy"])


def _check_deflate(name: str, actual: tuple[int, str], expected: tuple[int, str]) -> None:
    if actual != expected:
        raise ValueError(f"{name}: incompatible Deflate output from zlib {zlib.ZLIB_RUNTIME_VERSION} "
                         f"(compiled with {zlib.ZLIB_VERSION}); expected {expected[0]} bytes / {expected[1]}, "
                         f"got {actual[0]} bytes / {actual[1]}")


def _decoded_blocks(stream, entry: dict, packed_hash):
    stream.seek(entry["dataOffset"])
    if entry["method"] == zipfile.ZIP_STORED:
        for data in _blocks(stream, entry["compressedSize"]):
            packed_hash.update(data)
            yield data
        return

    decoder = zlib.decompressobj(PROFILE["wbits"])
    remaining = entry["size"]
    try:
        for data in _blocks(stream, entry["compressedSize"]):
            packed_hash.update(data)
            while True:
                limit = min(BUFFER_SIZE, remaining + 1)
                decoded = decoder.decompress(data, limit)
                remaining -= len(decoded)
                if decoder.unused_data or remaining < 0:
                    raise ValueError(f"{entry['path']}: Deflate exceeds declared stream bounds")
                if decoded:
                    yield decoded
                data = decoder.unconsumed_tail
                if not data and len(decoded) < limit:
                    break
        if not decoder.eof or remaining:
            raise ValueError(f"{entry['path']}: Deflate stream is truncated or has a size mismatch")
    except zlib.error as error:
        raise ValueError(f"{entry['path']}: invalid Deflate stream: {error}") from error


def _extract_entry(stream, entry: dict, output, *, prove_deflate: bool) -> tuple[str, str]:
    logical = hashlib.sha256()
    original = hashlib.sha256()
    crc = 0
    compressor = _compressor() if prove_deflate and entry["method"] == zipfile.ZIP_DEFLATED else None
    recompressed = hashlib.sha256()
    compressed_size = 0
    for data in _decoded_blocks(stream, entry, original):
        output.write(data)
        logical.update(data)
        crc = zlib.crc32(data, crc)
        if compressor is not None:
            encoded = compressor.compress(data)
            recompressed.update(encoded)
            compressed_size += len(encoded)
    if crc != entry["crc32"]:
        raise ValueError(f"ZIP payload CRC mismatch: {entry['path']}")
    if compressor is not None:
        encoded = compressor.flush()
        recompressed.update(encoded)
        _check_deflate(entry["path"], (compressed_size + len(encoded), recompressed.hexdigest()),
                       (entry["compressedSize"], original.hexdigest()))
    return logical.hexdigest(), original.hexdigest()


def _entry_data(stream, entries: dict, name: str) -> bytes:
    row = entries.get(name)
    if row is None or row["size"] > MAX_METADATA:
        raise ValueError(f"missing or oversize PlayerAssets catalog input: {name}")
    output = io.BytesIO()
    _extract_entry(stream, row, output, prove_deflate=False)
    return output.getvalue()


def _player_assets(read_entry, entries: dict) -> dict:
    from .resource_reader import read_catalog_bytes

    volume = entries[VOLUME]
    if volume["method"] != zipfile.ZIP_STORED:
        raise ValueError("the original bundle volume must be stored in ZIP")
    versions = _object(_json(read_entry(PLAYER_ASSETS + "versions.json")), "PlayerAssets versions")
    index = _object(_json(read_entry(PLAYER_ASSETS + "playerassets.json")), "PlayerAssets index")
    catalog = {}
    for category in _rows(versions.get("data"), "catalogs", len(entries), minimum=1):
        name = category.get("name")
        if not isinstance(name, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,80}", name):
            raise ValueError("invalid PlayerAssets catalog name")
        key = _digest(category.get("hash"), "catalog MD5", MD5)
        size = _integer(category.get("size"), "catalog size", 1, MAX_METADATA)
        path = f"{PLAYER_ASSETS}{name.lower()}_{key}.json"
        raw = read_entry(path)
        if (len(raw), hashlib.md5(raw, usedforsecurity=False).hexdigest()) != (size, key):
            raise ValueError(f"PlayerAssets catalog identity mismatch: {path}")
        for bundle in read_catalog_bytes(raw, name).bundles:
            if bundle.hash in catalog or len(catalog) == MAX_FILES:
                raise ValueError(f"duplicate or excessive PlayerAssets catalog entry: {bundle.hash}")
            catalog[bundle.hash] = bundle

    bundles, videos, seen = [], [], set()
    for row in _rows(index.get("data"), "PlayerAssets index entries", len(catalog), minimum=1):
        key = _digest(row.get("key"), "PlayerAssets index key", MD5)
        bundle = catalog.get(key)
        if bundle is None or key in seen:
            raise ValueError(f"missing or duplicate PlayerAssets bundle key: {key}")
        seen.add(key)
        offset = _integer(row.get("offset"), "PlayerAssets bundle index offset", high=volume["size"])
        mapping = {"md5": key, "size": bundle.size, "catalogName": bundle.name, "category": bundle.category}
        _verify_mapping(mapping)
        if offset:
            bundles.append(dict(mapping, path=_bundle_path(key), volumeOffset=offset - PREFIX_SIZE,
                                unityHeaderOffset=offset))
        else:
            videos.append(dict(mapping, apkPath=_video_path(key)))
    if seen != catalog.keys():
        raise ValueError("PlayerAssets index and original catalogs have different bundle keys")
    bundles.sort(key=lambda row: row["volumeOffset"])
    cursor = 0
    for row in bundles:
        if row["volumeOffset"] != cursor:
            raise ValueError(f"discontinuous PlayerAssets bundle offset: {row['path']}")
        cursor += _integer(row["size"], "catalogued bundle size", MIN_BUNDLE, min(FILE_LIMIT, volume["size"] - cursor))
    if cursor != volume["size"]:
        raise ValueError("catalogued bundles do not cover the original volume")
    for video in videos:
        row = entries.get(video["apkPath"])
        if row is None or video["size"] != row["size"]:
            raise ValueError(f"missing or invalid original video in the APK: {video['apkPath']}")
    return {"path": VOLUME, "prefixBytes": PREFIX_SIZE, "bundles": bundles,
            "externalVideos": sorted(videos, key=lambda row: row["apkPath"])}


def _check_bundle_header(data: bytes, size: int, name: str) -> None:
    if data[PREFIX_SIZE:PREFIX_SIZE + 8] != b"UnityFS\0":
        raise ValueError(f"missing original UnityFS header at offset {PREFIX_SIZE}: {name}")
    strings = data[PREFIX_SIZE + 12:].split(b"\0", 2)
    if len(strings) != 3 or len(strings[2]) < 8 or struct.unpack_from(">Q", strings[2])[0] != size - PREFIX_SIZE:
        raise ValueError(f"UnityFS size does not match the catalog boundary: {name}")


def _extract_bundles(source, entry: dict, bundle_volume: dict, root: Path) -> str:
    source.seek(entry["dataOffset"])
    volume, crc = hashlib.sha256(), 0
    for row in bundle_volume["bundles"]:
        path = root / row["path"]
        path.parent.mkdir(parents=True, exist_ok=True)
        sha = hashlib.sha256()
        md5 = hashlib.md5(usedforsecurity=False)
        with path.open("xb") as target:
            for index, data in enumerate(_blocks(source, row["size"])):
                if index == 0:
                    _check_bundle_header(data[:4096], row["size"], row["path"])
                sha.update(data)
                md5.update(data)
                volume.update(data)
                crc = zlib.crc32(data, crc)
                target.write(data)
        if md5.hexdigest() != row["md5"]:
            raise ValueError(f"catalogued bundle MD5 mismatch: {row['path']}")
        row["sha256"] = sha.hexdigest()
    if crc != entry["crc32"]:
        raise ValueError("original bundle volume CRC mismatch")
    return volume.hexdigest()


def _export_payloads(source, entries: list[dict], bundle_volume: dict | None, root: Path) -> list[dict]:
    files = []
    videos = {row["apkPath"]: row for row in bundle_volume["externalVideos"]} if bundle_volume else {}
    for entry in entries:
        name = entry["path"]
        if name == VOLUME:
            logical = compressed = _extract_bundles(source, entry, bundle_volume, root)
            files.extend({field: row[field] for field in ("path", "size", "sha256")} for row in bundle_volume["bundles"])
        else:
            relative = f"apk/{name}"
            path = root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            with path.open("xb") as target:
                logical, compressed = _extract_entry(source, entry, target, prove_deflate=True)
            if name in videos:
                with path.open("rb") as video:
                    _check_video(video, videos[name])
            files.append({"path": relative, "size": entry["size"], "sha256": logical})
        entry.update(logicalSha256=logical, compressedSha256=compressed)
    return files


def _check_video(stream, row: dict) -> None:
    first = _read_exact(stream, 8)
    md5 = hashlib.md5(first, usedforsecurity=False)
    for data in _blocks(stream, row["size"] - len(first)):
        md5.update(data)
    if first[4:8] != b"ftyp" or md5.hexdigest() != row["md5"]:
        raise ValueError(f"original external video identity mismatch: {row['apkPath']}")


def _descriptor(path: str, data: bytes) -> dict:
    return {"path": path, "size": len(data), "sha256": hashlib.sha256(data).hexdigest()}


def _write_export(source, size: int, digest: str, directory: Path) -> dict:
    entries, central_offset = _central_layout(source, 0, size)
    headers, end = _collect_headers(source, entries, central_offset)
    if size - end > MAX_METADATA:
        raise ValueError("ZIP tail metadata exceeds the size limit")
    tail = _read_at(source, end, size - end)
    by_name = {row["path"]: row for row in entries}
    bundle_volume = _player_assets(lambda name: _entry_data(source, by_name, name), by_name) if VOLUME in by_name else None
    files = _export_payloads(source, entries, bundle_volume, directory)
    for key, data in (("localHeaders", headers), ("tail", tail)):
        path = METADATA[key]
        target = directory / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        files.append(_descriptor(path, data))

    value = {
        "format": FORMAT,
        "schema": 1,
        "source": {"size": size, "sha256": digest},
        "compression": dict(PROFILE, producer={"python": sys.version.split()[0], "zlibCompile": zlib.ZLIB_VERSION,
                                               "zlibRuntime": zlib.ZLIB_RUNTIME_VERSION}),
        "files": sorted(files, key=lambda row: row["path"]),
        "metadata": METADATA.copy(),
        "entries": entries,
        "bundleVolume": bundle_volume,
    }
    _validate_manifest(value)
    data = (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    if len(data) > MAX_MANIFEST:
        raise ValueError("APK directory manifest exceeds the size limit")
    (directory / MANIFEST_NAME).write_bytes(data)
    return value


def _publish_new_file(pending: Path, output: Path) -> None:
    # Windows rename already refuses an existing target. On POSIX, link creation
    # gives the same no-replace semantics on the output filesystem.
    if os.name == "nt":
        pending.rename(output)
    else:
        os.link(pending, output)


def export_apk(source: Path, output_dir: Path, *, expected_identity: tuple[int, str] | None = None) -> dict:
    """Export logical files, complete bundles and the original ZIP container metadata."""
    source = checked_path(source)
    output_dir = separate_output(source, output_dir, "APK directory output")
    if output_dir.exists():
        raise ValueError(f"APK directory output already exists: {output_dir}")
    original = _regular(source)
    size = _integer(original.st_size, "source APK size", EOCD.size, zip_format.ZIP32_MAX_ARCHIVE_SIZE)
    if expected_identity is not None and size != expected_identity[0]:
        raise ValueError(f"source does not match the expected APK identity: {size} bytes")
    with source.open("rb") as stream:
        stamp = os.fstat(stream.fileno())
        if not os.path.samestat(original, stamp) or size != stamp.st_size:
            raise ValueError("source APK changed before export")
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
        _check_identity((size, digest), expected_identity)
        output_dir.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix=".apk-directory-", dir=output_dir.parent) as scratch:
            pending = Path(scratch) / "export"
            pending.mkdir()
            value = _write_export(stream, size, digest, pending)
            current = os.fstat(stream.fileno())
            if (current.st_size, current.st_mtime_ns, current.st_ctime_ns) != (
                    stamp.st_size, stamp.st_mtime_ns, stamp.st_ctime_ns):
                raise ValueError("source APK changed during export")
            output_dir = separate_output(source, output_dir, "APK directory output")
            # Claim the destination exclusively and place the manifest last. If
            # interrupted during publication, readers can identify an incomplete tree.
            output_dir.mkdir()
            for child in sorted(pending.iterdir()):
                if child.name != MANIFEST_NAME:
                    child.rename(output_dir / child.name)
            _publish_new_file(pending / MANIFEST_NAME, output_dir / MANIFEST_NAME)
    return value


def _input_bytes(paths: dict[str, Path], path: str, identity: tuple[int, str]) -> bytes:
    file = paths[path]
    if identity[0] > MAX_METADATA or _regular(file).st_size != identity[0]:
        raise ValueError(f"input size mismatch or metadata limit exceeded: {path}")
    with file.open("rb") as stream:
        data = stream.read(identity[0] + 1)
    if (len(data), hashlib.sha256(data).hexdigest()) != identity:
        raise ValueError(f"input identity mismatch: {path}")
    return data


def _validate_container(entries: list[dict], headers: bytes, tail: bytes, source_size: int) -> None:
    position, end = 0, 0
    raw = io.BytesIO(headers)
    for row in entries:
        local = position + row["headerOffset"] - end
        header = _local_header(raw, local, row)
        if len(header) != row["dataOffset"] - row["headerOffset"]:
            raise ValueError(f"ZIP local header size does not match the layout: {row['path']}")
        position = local + len(header)
        end = row["dataOffset"] + row["compressedSize"]
    central, offset = _central_layout(io.BytesIO(tail), end, source_size)
    if (offset - end > MAX_GAP or len(central) != len(entries)
            or any(any(record[field] != row[field] for field in ZIP_FIELDS)
                   for record, row in zip(central, entries))):
        raise ValueError("ZIP central directory does not match the entry layout")


def _payload_paths(entry: dict, value: dict):
    if entry["path"] == VOLUME:
        for bundle in value["bundleVolume"]["bundles"]:
            yield bundle["path"], bundle
    else:
        yield f"apk/{entry['path']}", None


def _checked_file_blocks(paths: dict[str, Path], path: str, identity: tuple[int, str],
                         bundle: dict | None, video: dict | None):
    file = paths[path]
    if _regular(file).st_size != identity[0]:
        raise ValueError(f"input size mismatch: {path}")
    sha = hashlib.sha256()
    md5 = hashlib.md5(usedforsecurity=False) if bundle or video else None
    with file.open("rb") as stream:
        for index, data in enumerate(_blocks(stream, identity[0])):
            if index == 0:
                if bundle:
                    _check_bundle_header(data[:4096], identity[0], path)
                if video and data[4:8] != b"ftyp":
                    raise ValueError(f"original external video header mismatch: {path}")
            sha.update(data)
            if md5 is not None:
                md5.update(data)
            yield data
        if stream.read(1) or sha.hexdigest() != identity[1]:
            raise ValueError(f"input identity mismatch: {path}")
        if md5 is not None and md5.hexdigest() != (bundle or video)["md5"]:
            raise ValueError(f"input MD5 mismatch: {path}")


def _replay_payload(paths: dict[str, Path], entry: dict, value: dict, files: dict, video: dict | None, emit) -> None:
    name = entry["path"]
    compressor = _compressor() if entry["method"] == zipfile.ZIP_DEFLATED else None
    logical, compressed = hashlib.sha256(), hashlib.sha256()
    packed, crc = 0, 0

    def write_compressed(data: bytes) -> None:
        nonlocal packed
        packed += len(data)
        compressed.update(data)
        if packed > entry["compressedSize"]:
            _check_deflate(name, (packed, compressed.hexdigest()), (entry["compressedSize"], entry["compressedSha256"]))
        emit(data)

    for relative, bundle in _payload_paths(entry, value):
        for data in _checked_file_blocks(paths, relative, files[relative], bundle, video):
            logical.update(data)
            crc = zlib.crc32(data, crc)
            if compressor is None:
                emit(data)
            else:
                write_compressed(compressor.compress(data))
    if (logical.hexdigest(), crc) != (entry["logicalSha256"], entry["crc32"]):
        raise ValueError(f"logical ZIP payload identity mismatch: {name}")
    if compressor is not None:
        write_compressed(compressor.flush())
        _check_deflate(name, (packed, compressed.hexdigest()), (entry["compressedSize"], entry["compressedSha256"]))


def _replay(paths: dict[str, Path], value: dict, files: dict, headers: bytes, tail: bytes, output=None) -> None:
    source_size, original_sha = _identity(value["source"])
    position = 0
    full = hashlib.sha256()

    def emit(data: bytes) -> None:
        nonlocal position
        position += len(data)
        if position > source_size:
            raise ValueError("restored APK exceeds the declared source size")
        full.update(data)
        if output is not None:
            output.write(data)

    meta_position = 0
    volume = value["bundleVolume"]
    videos = {row["apkPath"]: row for row in volume["externalVideos"]} if volume else {}
    for entry in value["entries"]:
        next_meta = meta_position + entry["dataOffset"] - position
        emit(headers[meta_position:next_meta])
        meta_position = next_meta
        _replay_payload(paths, entry, value, files, videos.get(entry["path"]), emit)
    emit(tail)
    if (position, full.hexdigest()) != (source_size, original_sha):
        raise ValueError(f"restored APK identity mismatch (zlib {zlib.ZLIB_RUNTIME_VERSION}): "
                         f"expected {source_size} bytes / {original_sha}, got {position} bytes / {full.hexdigest()}")


def _verify_player_assets(paths: dict[str, Path], volume: dict, entries: list[dict], files: dict) -> None:
    def read_entry(name: str) -> bytes:
        path = f"apk/{name}"
        if path not in files:
            raise ValueError(f"missing original PlayerAssets catalog or index input: {name}")
        return _input_bytes(paths, path, files[path])

    original = _player_assets(read_entry, {entry["path"]: entry for entry in entries})
    # SHA-256 is produced during export. The original catalog supplies each MD5.
    declared_bundles = [{key: val for key, val in row.items() if key != "sha256"} for row in volume["bundles"]]
    declared_videos = sorted(volume["externalVideos"], key=lambda row: row["apkPath"])
    if declared_bundles != original["bundles"] or declared_videos != original["externalVideos"]:
        raise ValueError("bundle and external video mapping does not match the original PlayerAssets catalog and index")


def _input_roots(path: Path, asset_root: Path | None) -> tuple[Path, ...]:
    if asset_root is None:
        return (path.parent,)
    assets = separate_output(path.parent, asset_root, "APK asset root")
    if not assets.is_dir():
        raise ValueError(f"APK asset root must be a directory: {assets}")
    return path.parent, assets


def _bind_inputs(path: Path, roots: tuple[Path, ...], files: dict) -> dict[str, Path]:
    if len(roots) == 1:
        verify_tree(path.parent, {path.name, *files})
        return {name: path.parent / name for name in files}

    primary, assets = roots
    asset_files = {name for name in files if asset_input(name)}
    primary_files = files.keys() - asset_files
    for name in primary_files:
        if asset_input(name.casefold()):
            raise ValueError(f"case alias of a split APK asset prefix: {name}")
    verify_tree(primary, {path.name, *primary_files}, label="APK primary input")
    verify_tree(assets, asset_files, label="APK asset input")
    return {name: (assets if name in asset_files else primary) / name for name in files}


def _verified_inputs(paths: dict[str, Path], value: dict, files: dict) -> tuple[bytes, bytes]:
    headers = _input_bytes(paths, METADATA["localHeaders"], files[METADATA["localHeaders"]])
    tail = _input_bytes(paths, METADATA["tail"], files[METADATA["tail"]])
    _validate_container(value["entries"], headers, tail, value["source"]["size"])
    if value["bundleVolume"] is not None:
        _verify_player_assets(paths, value["bundleVolume"], value["entries"], files)
    return headers, tail


def verify_directory(
    manifest_path: Path, *, expected_identity: tuple[int, str] | None = None,
    asset_root: Path | None = None, expected_manifest_identity: tuple[int, str] | None = None,
) -> dict:
    """Verify every input, compressed stream and the identity of the reconstructed APK."""
    path, value, files = _load_manifest(manifest_path, expected_manifest_identity=expected_manifest_identity)
    _check_identity(_identity(value["source"]), expected_identity)
    paths = _bind_inputs(path, _input_roots(path, asset_root), files)
    headers, tail = _verified_inputs(paths, value, files)
    _replay(paths, value, files, headers, tail)
    return value


def _apk_output(roots: tuple[Path, ...], output: Path) -> Path:
    for root in roots:
        output = separate_output(root, output, "APK output")
    return output


def restore_apk(
    manifest_path: Path, output: Path, *, expected_identity: tuple[int, str] | None = None,
    asset_root: Path | None = None, expected_manifest_identity: tuple[int, str] | None = None,
) -> dict:
    """Atomically publish the verified APK to a new file without replacing any output."""
    path, value, files = _load_manifest(manifest_path, expected_manifest_identity=expected_manifest_identity)
    _check_identity(_identity(value["source"]), expected_identity)
    roots = _input_roots(path, asset_root)
    target = _apk_output(roots, output)
    if target.exists():
        raise FileExistsError(f"APK output already exists: {target}")
    paths = _bind_inputs(path, roots, files)
    headers, tail = _verified_inputs(paths, value, files)
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".apk-directory-", dir=target.parent) as scratch:
        pending = Path(scratch) / "apk"
        with pending.open("wb") as stream:
            _replay(paths, value, files, headers, tail, output=stream)
        _publish_new_file(pending, _apk_output(roots, output))
    return value


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    export = commands.add_parser("export", help="export the fixed official APK into a directory")
    export.add_argument("--source", required=True, type=Path)
    export.add_argument("--output-dir", required=True, type=Path)
    restore = commands.add_parser("restore", help="restore the exact fixed official APK from a directory")
    restore.add_argument("--manifest", required=True, type=Path)
    restore.add_argument("--asset-root", type=Path, help="separate directory containing apk/assets and bundles")
    restore.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    try:
        if args.command == "export":
            result = export_apk(args.source, args.output_dir, expected_identity=project_inputs.APK_IDENTITY)
        else:
            result = restore_apk(args.manifest, args.output, expected_identity=project_inputs.APK_IDENTITY,
                                 asset_root=args.asset_root)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    print(f"Official APK: {result['source']['size']} bytes, SHA-256 {result['source']['sha256']}")


if __name__ == "__main__":
    main()
