"""Rebuild an APK from an original ZIP and explicit file changes."""

from __future__ import annotations

import argparse
import copy
import hashlib
import io
import json
import os
import re
import struct
import tempfile
import zipfile
import zlib
from pathlib import Path


MANIFEST = "AndroidManifest.xml"
RESOURCE_TABLE = "resources.arsc"
PLAYERASSETS = "assets/PlayerAssets/playerassets.json"
CHUNK = 1024 * 1024
ZIP32_MAX = 0xFFFFFFFE
ZIP32_MAX_COUNT = 0xFFFE
ZIP32_MAX_ARCHIVE_SIZE = 0xFFFFFFFF
FIXED_DATE = (1980, 1, 1, 0, 0, 0)
LOCAL = struct.Struct("<4s5H3I2H")
CENTRAL = struct.Struct("<4s6H3I5H2I")
END = struct.Struct("<4s4H2IH")
STORED = zipfile.ZIP_STORED
DEFLATED = zipfile.ZIP_DEFLATED


def check_zip32(*values: int) -> None:
    if any(value < 0 or value > ZIP32_MAX for value in values):
        raise ValueError("APK exceeds the classic ZIP32 size or offset limit")


def zip_times(info: zipfile.ZipInfo) -> tuple[int, int]:
    year, month, day, hours, minutes, seconds = info.date_time
    return hours << 11 | minutes << 5 | seconds // 2, (year - 1980) << 9 | month << 5 | day


def encoded_name(info: zipfile.ZipInfo) -> bytes:
    encoding = "utf-8" if info.flag_bits & 0x800 else "cp437"
    return info.filename.encode(encoding)


def local_record(info: zipfile.ZipInfo, extra: bytes) -> bytes:
    check_zip32(info.compress_size, info.file_size)
    name = encoded_name(info)
    return LOCAL.pack(
        b"PK\x03\x04", info.extract_version, info.flag_bits, info.compress_type,
        *zip_times(info), info.CRC, info.compress_size, info.file_size, len(name), len(extra),
    ) + name + extra


def central_record(info: zipfile.ZipInfo) -> bytes:
    check_zip32(info.header_offset, info.compress_size, info.file_size)
    name = encoded_name(info)
    extra, comment = info.extra, info.comment
    return CENTRAL.pack(
        b"PK\x01\x02", info.create_system << 8 | info.create_version,
        info.reserved << 8 | info.extract_version, info.flag_bits, info.compress_type,
        *zip_times(info), info.CRC, info.compress_size, info.file_size,
        len(name), len(extra), len(comment), 0, info.internal_attr, info.external_attr,
        info.header_offset,
    ) + name + extra + comment


def end_record(count: int, directory_size: int, directory_offset: int, comment: bytes = b"") -> bytes:
    check_zip32(directory_size, directory_offset)
    archive_size = directory_offset + directory_size + END.size + len(comment)
    if archive_size > ZIP32_MAX_ARCHIVE_SIZE:
        raise ValueError("APK exceeds the classic ZIP32 archive size limit")
    if not 0 <= count <= ZIP32_MAX_COUNT:
        raise ValueError("APK exceeds the classic ZIP32 entry limit")
    return END.pack(b"PK\x05\x06", 0, 0, count, count, directory_size, directory_offset, len(comment)) + comment


def validate_name(name: str) -> None:
    parts = name.removesuffix("/").split("/")
    if (any(part in ("", ".", "..") for part in parts)
            or any(c in name for c in "\\:")
            or any(ord(c) < 32 for c in name)
            or len(name.encode("utf-8")) > 0xFFFF):
        raise ValueError(f"invalid ZIP path {name!r}")


def old_signature(name: str) -> bool:
    prefix, _, filename = name.upper().rpartition("/")
    return prefix == "META-INF" and (
        filename == "MANIFEST.MF"
        or filename.startswith("SIG-")
        or filename.endswith((".SF", ".RSA", ".DSA", ".EC"))
    )


def strip_zip_extra(extra: bytes, *, local: bool = False) -> bytes:
    """Drop ZIP64 and alignment records. zipalign rebuilds physical padding."""
    kept = []
    cursor = 0
    while cursor < len(extra):
        if local and len(extra) - cursor < 4 and not any(extra[cursor:]):
            break  # older zipalign writes 1–3 unstructured zero bytes
        if cursor + 4 > len(extra):
            raise ValueError("truncated ZIP extra record")
        kind, length = struct.unpack_from("<HH", extra, cursor)
        end = cursor + 4 + length
        if end > len(extra):
            raise ValueError("truncated ZIP extra payload")
        if kind not in (0x0001, 0xD935):
            kept.append(extra[cursor:end])
        cursor = end
    return b"".join(kept)


def existing_local_extra(source, info: zipfile.ZipInfo) -> bytes:
    source.seek(info.header_offset)
    record = source.read(LOCAL.size)
    if len(record) != LOCAL.size:
        raise ValueError(f"truncated ZIP local header for {info.filename!r}")
    signature, _, flags, method, *_, name_size, extra_size = LOCAL.unpack(record)
    name = source.read(name_size)
    if (signature != b"PK\x03\x04" or name != encoded_name(info)
            or flags != info.flag_bits or method != info.compress_type):
        raise ValueError(f"ZIP local header disagrees with central directory for {info.filename!r}")
    extra = source.read(extra_size)
    if len(extra) != extra_size:
        raise ValueError(f"truncated ZIP local extra data for {info.filename!r}")
    return strip_zip_extra(extra, local=True)


def copy_compressed(source, output, size: int) -> None:
    remaining = size
    while remaining:
        block = source.read(min(CHUNK, remaining))
        if not block:
            raise ValueError("truncated ZIP payload")
        output.write(block)
        remaining -= len(block)


def unchanged_info(original: zipfile.ZipInfo, offset: int) -> zipfile.ZipInfo:
    if original.compress_type not in (STORED, DEFLATED) or original.flag_bits & ~0x80E:
        raise ValueError(f"unsupported APK ZIP method or flags for {original.filename!r}")
    if original.volume:
        raise ValueError("split ZIP is unsupported")
    info = copy.copy(original)
    info.header_offset = offset
    info.flag_bits &= ~0x8  # CRC and sizes are in the new local header
    info.extra = strip_zip_extra(info.extra)
    return info


def new_zipinfo(name: str, offset: int) -> zipfile.ZipInfo:
    info = zipfile.ZipInfo(name, FIXED_DATE)
    info.header_offset = offset
    info.flag_bits = 0x800
    info.external_attr = 0o100644 << 16
    info.CRC = info.compress_size = 0
    return info


def payload_stream(payload: bytes | Path):
    return io.BytesIO(payload) if isinstance(payload, bytes) else Path(payload).open("rb")


def write_payload(output, info: zipfile.ZipInfo, extra: bytes, payload: bytes | Path) -> str:
    """Write sampled input once, then fill in size/CRC in its local header."""
    crc, size = 0, 0
    sha256 = hashlib.sha256()
    compressor = zlib.compressobj(wbits=-15) if info.compress_type == DEFLATED else None
    info.CRC = info.compress_size = info.file_size = 0
    output.write(local_record(info, extra))
    data_offset = output.tell()
    with payload_stream(payload) as source:
        while block := source.read(CHUNK):
            size += len(block)
            check_zip32(size)
            crc = zlib.crc32(block, crc)
            sha256.update(block)
            output.write(compressor.compress(block) if compressor else block)
            check_zip32(output.tell())
    if compressor:
        output.write(compressor.flush())
    end = output.tell()
    check_zip32(end)
    info.CRC, info.file_size, info.compress_size = crc, size, end - data_offset
    output.seek(info.header_offset)
    output.write(local_record(info, extra))
    output.seek(end)
    return sha256.hexdigest()


def same_file(path: Path, other: Path) -> bool:
    if path.resolve() == other.resolve():
        return True
    return path.exists() and other.exists() and path.samefile(other)


def rebuild_apk(
    source: Path,
    output: Path,
    *,
    replacements: dict[str, bytes | Path] | None = None,
    additions: dict[str, bytes | Path] | None = None,
) -> list[dict]:
    """Copy official compressed data verbatim and write a new unsigned archive."""
    source, output = Path(source), Path(output)
    replacements, additions = replacements or {}, additions or {}
    inputs = [source]
    for name, payload in [*replacements.items(), *additions.items()]:
        validate_name(name)
        if name.endswith("/") or old_signature(name):
            raise ValueError(f"cannot change ZIP path {name!r}")
        if not isinstance(payload, bytes):
            inputs.append(Path(payload))
    if any(same_file(output, path) for path in inputs):
        raise ValueError("output APK aliases an input file")

    with source.open("rb") as original, zipfile.ZipFile(original) as archive:
        files = archive.infolist()
        names = set()
        for info in files:
            name = info.orig_filename
            validate_name(name)
            if name in names:
                raise ValueError(f"duplicate ZIP path {name!r}")
            names.add(name)
        if missing := replacements.keys() - names:
            raise ValueError(f"replacement paths not found in source: {sorted(missing)}")
        if collision := additions.keys() & names:
            raise ValueError(f"addition paths collide with source: {sorted(collision)}")
        if len(files) + len(additions) - sum(old_signature(i.filename) for i in files) > ZIP32_MAX_COUNT:
            raise ValueError("APK exceeds the classic ZIP32 entry limit")
        output.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=output.parent, delete=False, prefix=".apk-") as sink:
            temp = Path(sink.name)
            try:
                infos, inventory = write_entries(sink, original, files, replacements, additions)
                directory_offset = sink.tell()
                for info in infos:
                    sink.write(central_record(info))
                sink.write(end_record(len(infos), sink.tell() - directory_offset, directory_offset, archive.comment))
                sink.close()
                os.replace(temp, output)
            finally:
                sink.close()
                temp.unlink(missing_ok=True)
    return inventory


def write_entries(sink, source, files, replacements, additions) -> tuple[list, list]:
    infos, inventory = [], []
    entries = [(info.filename, info) for info in files if not old_signature(info.filename)]
    entries.extend((name, None) for name in sorted(additions))
    for name, original in entries:
        offset = sink.tell()
        check_zip32(offset)
        extra = b""
        if original is None:
            info = new_zipinfo(name, offset)
            origin, payload = "addition", additions[name]
        else:
            info = unchanged_info(original, offset)
            extra = existing_local_extra(source, original)
            origin, payload = ("replacement", replacements[name]) if name in replacements else ("original", None)
        if payload is None:
            check_zip32(offset + LOCAL.size + len(encoded_name(info)) + len(extra) + info.compress_size)
            sink.write(local_record(info, extra))
            copy_compressed(source, sink, info.compress_size)
        else:
            sha256 = write_payload(sink, info, extra, payload)
        infos.append(info)
        item = {
            "path": name, "source": origin, "size": info.file_size,
            "compressedSize": info.compress_size, "crc32": f"{info.CRC:08x}",
        }
        if payload is not None:
            item["sha256"] = sha256
        inventory.append(item)
    return infos, inventory


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key {key!r}")
        result[key] = value
    return result


JSON_STRING = re.compile(rb'"(?:[^"\\]|\\.)*"')
JSON_MEMBER_BOOLEAN = re.compile(rb"[ \t\r\n]*:[ \t\r\n]*(true|false)")


def reject_json_constant(token: str) -> None:
    raise ValueError(f"invalid JSON constant {token!r}")


def override_playerassets(data: bytes, updatable: bool) -> bytes:
    if not isinstance(updatable, bool):
        raise ValueError("updatable override must be boolean")
    matches = []

    def collect_fields(pairs):
        fields = unique_object(pairs)
        if "updatable" in fields:
            matches.append(fields["updatable"])
        return fields

    json.loads(
        data.decode("utf-8-sig"), object_pairs_hook=collect_fields,
        parse_float=str, parse_int=str, parse_constant=reject_json_constant,
    )
    if len(matches) != 1 or not isinstance(matches[0], bool):
        raise ValueError("expected one boolean playerassets updatable field")
    if matches[0] == updatable:
        return data

    # JSON validation above lets us scan complete string tokens without interpreting
    # numbers or accidentally matching quotes inside a string value.
    for token in JSON_STRING.finditer(data):
        boolean = JSON_MEMBER_BOOLEAN.match(data, token.end())
        if boolean is not None and json.loads(token[0]) == "updatable":
            start, end = boolean.span(1)
            return data[:start] + (b"true" if updatable else b"false") + data[end:]
    raise ValueError("could not locate playerassets updatable token")


XML = 0x0003
TABLE = 0x0002
TABLE_PACKAGE = 0x0200
TABLE_PACKAGE_NAME_OFFSET = 12
TABLE_PACKAGE_NAME_BYTES = 256
TABLE_PACKAGE_MIN_HEADER = 284
STRING_POOL = 0x0001
RESOURCE_MAP = 0x0180
START_ELEMENT = 0x0102
END_ELEMENT = 0x0103
NO_INDEX = 0xFFFFFFFF
TYPE_STRING = 0x03
TYPE_INTEGER = 0x10
TYPE_BOOLEAN = 0x12
ANDROID = "http://schemas.android.com/apk/res/android"
ANDROID_PACKAGE_NAME = re.compile(r"[a-zA-Z][\w]*(?:\.[a-zA-Z][\w]*)+", re.ASCII)
ANDROID_ATTRS = {
    "label": 0x01010001, "name": 0x01010003, "exported": 0x01010010, "screenOrientation": 0x0101001E,
}
XML_HEADER = struct.Struct("<HHI")
ATTRIBUTE = struct.Struct("<IIIHBBI")
COMPONENTS = {"application", "activity", "activity-alias", "provider", "receiver", "service",
              "instrumentation"}
USES_PERMISSIONS = {"uses-permission", "uses-permission-sdk-23", "uses-permission-sdk-m"}
PERMISSIONS = {"permission", "permission-group", "permission-tree"} | USES_PERMISSIONS


def chunk_header(data, offset: int = 0) -> tuple[int, int, int]:
    if offset + XML_HEADER.size > len(data):
        raise ValueError("truncated binary XML chunk header")
    kind, header_size, size = XML_HEADER.unpack_from(data, offset)
    if not XML_HEADER.size <= header_size <= size <= len(data) - offset:
        raise ValueError("invalid binary XML chunk size")
    return kind, header_size, size


def resource_chunk_header(data: bytes, offset: int, limit: int) -> tuple[int, int, int]:
    remaining = limit - offset
    if remaining < XML_HEADER.size:
        raise ValueError("truncated resource table chunk header")
    kind, header_size, size = XML_HEADER.unpack_from(data, offset)
    if not XML_HEADER.size <= header_size <= size <= remaining or (header_size | size) % 4:
        raise ValueError(f"invalid resource table chunk bounds at offset {offset}")
    return kind, header_size, size


def resource_chunks(data: bytes, start: int, end: int):
    while start < end:
        kind, header_size, size = resource_chunk_header(data, start, end)
        yield start, kind, header_size, size
        start += size


def resource_package_name(data: bytes, offset: int, header_size: int, size: int) -> str:
    if header_size < TABLE_PACKAGE_MIN_HEADER:
        raise ValueError("truncated resource table package header")
    name_start = offset + TABLE_PACKAGE_NAME_OFFSET
    name_end = name_start + TABLE_PACKAGE_NAME_BYTES
    field = data[name_start:name_end]
    terminator = next((index for index in range(0, len(field), 2) if field[index:index + 2] == b"\0\0"), 0)
    if terminator == 0:
        raise ValueError("empty or unterminated resource table package name")
    name = field[:terminator].decode("utf-16-le")
    string_pools = {
        child_offset - offset
        for child_offset, child_kind, _, _ in resource_chunks(data, offset + header_size, offset + size)
        if child_kind == STRING_POOL
    }
    type_strings, _, key_strings = struct.unpack_from("<III", data, name_end)
    if any(relative and relative not in string_pools for relative in (type_strings, key_strings)):
        raise ValueError(f"invalid string pool offset in resource table package {name!r}")
    return name


def rewrite_resource_table(data: bytes, original_package: str, package_name: str) -> bytes:
    """Change only the matching ResTable_package name. Resource IDs remain valid."""
    if (not ANDROID_PACKAGE_NAME.fullmatch(package_name)
            or len(package_name) >= TABLE_PACKAGE_NAME_BYTES // 2):
        raise ValueError(f"invalid resource table package name {package_name!r}")
    if not original_package or original_package == package_name:
        raise ValueError("resource table requires distinct original and standalone package names")
    kind, header_size, size = resource_chunk_header(data, 0, len(data))
    if kind != TABLE or header_size < 12 or size != len(data):
        raise ValueError("expected a complete Android resource table")
    expected_count = struct.unpack_from("<I", data, 8)[0]
    packages = []
    for offset, kind, package_header, package_size in resource_chunks(data, header_size, size):
        if kind == TABLE_PACKAGE:
            name = resource_package_name(data, offset, package_header, package_size)
            packages.append((name, offset))
    if len(packages) != expected_count:
        raise ValueError("resource table package count disagrees with its header")
    matches = [offset for name, offset in packages if name == original_package]
    if len(matches) != 1:
        raise ValueError(f"expected exactly one resource table package named {original_package!r}")
    if any(name == package_name for name, _ in packages):
        raise ValueError(f"resource table package already named {package_name!r}")
    start = matches[0] + TABLE_PACKAGE_NAME_OFFSET
    field = package_name.encode("utf-16-le").ljust(TABLE_PACKAGE_NAME_BYTES, b"\0")
    return data[:start] + field + data[start + TABLE_PACKAGE_NAME_BYTES:]


def read_string_length(data: bytes, offset: int, unit: int) -> tuple[int, int]:
    value = int.from_bytes(data[offset:offset + unit], "little")
    high_bit = 1 << (unit * 8 - 1)
    offset += unit
    if value & high_bit:
        next_value = int.from_bytes(data[offset:offset + unit], "little")
        value = (value & (high_bit - 1)) << (unit * 8) | next_value
        offset += unit
    return value, offset


def encode_string_length(value: int, unit: int) -> bytes:
    split = unit * 8
    high_bit = 1 << (split - 1)
    if value < high_bit:
        return value.to_bytes(unit, "little")
    if value >= 1 << (2 * split - 1):
        raise ValueError("binary XML string is too long")
    return ((value >> split) | high_bit).to_bytes(unit, "little") + (value % (1 << split)).to_bytes(unit, "little")


class StringPool:
    def __init__(self, chunk: bytes):
        _, header_size, size = chunk_header(chunk)
        if header_size != 28:
            raise ValueError("unsupported binary XML string pool header")
        count, style_count, self.flags, string_start, style_start = struct.unpack_from("<5I", chunk, 8)
        table_end = header_size + 4 * (count + style_count)
        if not table_end <= string_start <= (style_start or size) <= size:
            raise ValueError("invalid binary XML string pool offsets")
        if bool(style_count) != bool(style_start):
            raise ValueError("invalid binary XML style pool")
        self.offsets = list(struct.unpack_from(f"<{count}I", chunk, header_size))
        self.table_tail = chunk[header_size + 4 * count:string_start]
        self.style_count = style_count
        self.styles = chunk[style_start:] if style_start else b""
        self.data = bytearray(chunk[string_start:style_start or size])
        self.utf8 = bool(self.flags & 0x100)
        self.values = [self.decode(offset) for offset in self.offsets]
        self.original_count = count
        self.indexes = {value: index for index, value in reversed(list(enumerate(self.values)))}

    def decode(self, offset: int) -> str:
        unit = 1 if self.utf8 else 2
        size, offset = read_string_length(self.data, offset, unit)
        if self.utf8:
            size, offset = read_string_length(self.data, offset, 1)
        end = offset + size * unit
        if end + unit > len(self.data) or any(self.data[end:end + unit]):
            raise ValueError("invalid binary XML string data")
        encoding = "utf-8" if self.utf8 else "utf-16-le"
        return self.data[offset:end].decode(encoding, errors="surrogatepass")

    def get(self, index: int) -> str | None:
        if index == NO_INDEX:
            return None
        if not 0 <= index < len(self.values):
            raise ValueError("invalid binary XML string reference")
        return self.values[index]

    def intern(self, value: str) -> int:
        if value in self.indexes:
            return self.indexes[value]
        utf16 = value.encode("utf-16-le")
        unit_count = len(utf16) // 2
        if self.utf8:
            utf8 = value.encode("utf-8")
            data = encode_string_length(unit_count, 1) + encode_string_length(len(utf8), 1) + utf8 + b"\0"
        else:
            data = encode_string_length(unit_count, 2) + utf16 + b"\0\0"
        index = len(self.offsets)
        self.indexes[value] = index
        self.values.append(value)
        self.offsets.append(len(self.data))
        self.data.extend(data)
        return index

    def encode(self) -> bytes:
        offsets = struct.pack(f"<{len(self.offsets)}I", *self.offsets)
        start = 28 + len(offsets) + len(self.table_tail)
        data = self.data + b"\0" * (-len(self.data) % 4)
        styles_start = start + len(data) if self.style_count else 0
        flags = self.flags if len(self.offsets) == self.original_count else self.flags & ~1
        return struct.pack("<HHI5I", STRING_POOL, 28, start + len(data) + len(self.styles),
                           len(self.offsets), self.style_count, flags, start, styles_start
                           ) + offsets + self.table_tail + data + self.styles


class BinaryManifest:
    def __init__(self, data: bytes):
        kind, header_size, size = chunk_header(data)
        if kind != XML or header_size != 8 or size != len(data):
            raise ValueError("expected a complete Android binary XML document")
        self.chunks = []
        self.resources = []
        self.resource_index = None
        offset = header_size
        while offset < size:
            kind, header_size, chunk_size = chunk_header(data, offset)
            chunk = bytearray(data[offset:offset + chunk_size])
            if kind == RESOURCE_MAP:
                if self.resource_index is not None or (chunk_size - header_size) % 4:
                    raise ValueError("invalid binary XML resource map")
                self.resource_index = len(self.chunks)
                self.resources = list(struct.unpack_from(f"<{(chunk_size - header_size) // 4}I", chunk, header_size))
            self.chunks.append(chunk)
            offset += chunk_size
        if not self.chunks or chunk_header(self.chunks[0])[0] != STRING_POOL:
            raise ValueError("binary XML string pool missing")
        self.pool = StringPool(self.chunks[0])

    def package_name(self) -> str:
        for node in self.chunks:
            if chunk_header(node)[0] != START_ELEMENT:
                continue
            tag, attrs = self.fields(node)
            offset = attrs.get((None, "package"))
            if tag == "manifest" and offset is not None and (name := self.string_at(node, offset)):
                return name
            break
        raise ValueError("original package missing from binary XML manifest")

    def encode(self) -> bytes:
        self.chunks[0] = self.pool.encode()
        if self.resources:
            resource_map = XML_HEADER.pack(RESOURCE_MAP, 8, 8 + 4 * len(self.resources))
            resource_map += struct.pack(f"<{len(self.resources)}I", *self.resources)
            if self.resource_index is None:
                self.chunks.insert(1, resource_map)
            else:
                self.chunks[self.resource_index] = resource_map
        body = b"".join(self.chunks)
        return XML_HEADER.pack(XML, 8, 8 + len(body)) + body

    def attr_index(self, name: str) -> int:
        res_id = ANDROID_ATTRS[name]
        if res_id in self.resources:
            return self.resources.index(res_id)
        index = self.pool.intern(name)
        if index < len(self.resources) and self.resources[index]:
            raise ValueError(f"binary XML Android resource name conflict: {name}")
        self.resources.extend([0] * max(0, index + 1 - len(self.resources)))
        self.resources[index] = res_id
        return index

    def fields(self, node: bytearray):
        _, header, size = chunk_header(node)
        if size < header + 20:
            raise ValueError("truncated binary XML element")
        _, name, start, stride, count = struct.unpack_from("<IIHHH", node, header)
        if start < 20 or stride < ATTRIBUTE.size or header + start + stride * count > size:
            raise ValueError("invalid binary XML attribute offsets")
        attrs = {}
        for index in range(count):
            cursor = header + start + stride * index
            namespace, key, _, _, _, _, _ = ATTRIBUTE.unpack_from(node, cursor)
            attrs[self.pool.get(namespace), self.pool.get(key)] = cursor
        return self.pool.get(name), attrs

    def string_at(self, node: bytearray, offset: int) -> str | None:
        _, _, raw, _, _, kind, data = ATTRIBUTE.unpack_from(node, offset)
        return self.pool.get(data if kind == TYPE_STRING else raw)

    def replace_string(self, node: bytearray, offset: int, value: str) -> None:
        string = self.pool.intern(value)
        struct.pack_into("<IHBBI", node, offset + 8, string, 8, 0, TYPE_STRING, string)

    def android_attribute(self, key: str, value: str | bool | int) -> bytes:
        namespace = self.pool.intern(ANDROID)
        name = self.attr_index(key)
        if isinstance(value, str):
            index = self.pool.intern(value)
            return ATTRIBUTE.pack(namespace, name, index, 8, 0, TYPE_STRING, index)
        if isinstance(value, bool):
            return ATTRIBUTE.pack(namespace, name, NO_INDEX, 8, 0, TYPE_BOOLEAN, NO_INDEX if value else 0)
        return ATTRIBUTE.pack(namespace, name, NO_INDEX, 8, 0, TYPE_INTEGER, value)

    def element(self, tag: str, **attrs: str | bool | int) -> tuple[bytes, bytes]:
        name_index = self.pool.intern(tag)
        ordered = sorted(attrs, key=ANDROID_ATTRS.__getitem__)
        attributes = b"".join(self.android_attribute(key, attrs[key]) for key in ordered)
        start = struct.pack("<HHI4I6H", START_ELEMENT, 16, 36 + len(attributes),
                            0, NO_INDEX, NO_INDEX, name_index, 20, 20, len(attrs), 0, 0, 0)
        end = struct.pack("<HHI4I", END_ELEMENT, 16, 24, 0, NO_INDEX, NO_INDEX, name_index)
        return start + attributes, end

    def launcher_chunks(self, launcher: str) -> list[bytes]:
        activity, end_activity = self.element("activity", name=launcher, exported=True, screenOrientation=0)
        filter_, end_filter = self.element("intent-filter")
        action, end_action = self.element("action", name="android.intent.action.MAIN")
        category, end_category = self.element("category", name="android.intent.category.LAUNCHER")
        return [activity, filter_, action, end_action, category, end_category, end_filter, end_activity]


def package_prefix(value: str, old: str, new: str) -> str:
    if value == old or value.startswith(old + "."):
        return new + value[len(old):]
    return value


def rewrite_manifest(
    data: bytes,
    package_name: str,
    label: str,
    *,
    launcher_class: str | None = None,
    application_class: str | None = None,
    remove_permissions: set[str] | None = None,
) -> bytes:
    """Change standalone identity without rewriting original resource or class references."""
    if not ANDROID_PACKAGE_NAME.fullmatch(package_name):
        raise ValueError(f"invalid Android package name {package_name!r}")
    if not label or "\0" in label:
        raise ValueError("invalid Android application label")
    for label_, class_ in (("launcher", launcher_class), ("application", application_class)):
        if class_ is not None and (
            not class_.startswith(package_name + ".")
            or not re.fullmatch(r"[A-Za-z_][\w$]*(\.[A-Za-z_][\w$]*)+", class_, re.ASCII)
        ):
            raise ValueError(f"{label_} class must belong to the standalone package")

    manifest = BinaryManifest(data)
    stack = []
    removed = set()
    requested_permissions = set(remove_permissions or ())
    removed_permissions = set()
    old = None
    application_end = None
    for index, node in enumerate(manifest.chunks):
        kind, header, _ = chunk_header(node)
        if kind == END_ELEMENT:
            tag = manifest.pool.get(struct.unpack_from("<I", node, header + 4)[0])
            if not stack or tag != stack[-1][0]:
                raise ValueError("unbalanced binary XML element")
            _, start = stack.pop()
            if start in removed:
                removed.update(range(start, index + 1))
            if tag == "application":
                application_end = index
            continue
        if kind != START_ELEMENT:
            continue
        tag, attrs = manifest.fields(node)
        stack.append((tag, index))
        if tag == "manifest":
            package_offset = attrs.get((None, "package"))
            old = manifest.string_at(node, package_offset) if package_offset is not None else None
            if not old or old == package_name:
                raise ValueError("standalone package must differ from the original package")
            manifest.replace_string(node, package_offset, package_name)
        if old is None:
            raise ValueError("original package missing from binary XML manifest")
        if tag == "application" and application_class and (ANDROID, "name") not in attrs:
            raise ValueError("original application class missing from binary XML manifest")
        for (namespace, key), offset in attrs.items():
            if namespace != ANDROID:
                continue
            value = manifest.string_at(node, offset)
            if tag == "application" and key == "label":
                updated = label
            elif tag == "application" and key == "name" and application_class:
                updated = application_class
            elif value is None:
                continue
            elif tag in USES_PERMISSIONS and key == "name" and value in requested_permissions:
                removed.add(index)
                removed_permissions.add(value)
                updated = value
            elif tag == "provider" and key == "authorities":
                updated = ";".join(package_prefix(part, old, package_name) for part in value.split(";"))
            elif (key in {"taskAffinity", "permission", "permissionGroup", "readPermission", "writePermission"}
                  or (tag in PERMISSIONS and key == "name")):
                updated = package_prefix(value, old, package_name)
            elif (tag in COMPONENTS and key in {"name", "targetActivity", "parentActivity"}
                  or tag == "application" and key in {"backupAgent", "appComponentFactory", "manageSpaceActivity"}):
                if value == launcher_class:
                    raise ValueError(f"launcher class already present: {launcher_class}")
                updated = old + value if value.startswith(".") else (old + "." + value if "." not in value else value)
            else:
                updated = value
            if updated != value:
                manifest.replace_string(node, offset, updated)
        if launcher_class and tag == "category" and [item[0] for item in stack[-4:]] in (
            ["application", "activity", "intent-filter", "category"],
            ["application", "activity-alias", "intent-filter", "category"],
        ):
            name_offset = attrs.get((ANDROID, "name"))
            if name_offset is not None and manifest.string_at(node, name_offset) == "android.intent.category.LAUNCHER":
                removed.add(index)

    if stack or old is None or application_end is None:
        raise ValueError("missing or unbalanced binary XML manifest/application elements")
    if missing := requested_permissions - removed_permissions:
        raise ValueError(f"requested uses-permission absent from manifest: {sorted(missing)}")
    if removed or launcher_class:
        retained = []
        for index, chunk in enumerate(manifest.chunks):
            if launcher_class and index == application_end:
                retained.extend(manifest.launcher_chunks(launcher_class))
            if index not in removed:
                retained.append(chunk)
        manifest.chunks = retained
    return manifest.encode()


def file_assignments(values: list[str]) -> dict[str, Path]:
    assignments = {}
    for item in values:
        name, equals, file = item.partition("=")
        if not equals or not name or not file or name in assignments:
            raise ValueError(f"expected unique ARCHIVE_PATH=FILE assignment, got {item!r}")
        assignments[name] = Path(file)
    return assignments


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--package-name", default="dev.fallstar.standalone")
    parser.add_argument("--label", default="星落·单机版")
    parser.add_argument("--launcher-class")
    parser.add_argument("--application-class")
    parser.add_argument("--remove-permission", action="append", default=[])
    parser.add_argument("--playerassets-updatable", choices=["true", "false"])
    parser.add_argument("--replace", action="append", default=[], metavar="ARCHIVE_PATH=FILE")
    parser.add_argument("--add", action="append", default=[], metavar="ARCHIVE_PATH=FILE")
    parser.add_argument("--inventory", type=Path)
    args = parser.parse_args()
    try:
        replacements = file_assignments(args.replace)
        additions = file_assignments(args.add)
        if args.inventory:
            inputs_outputs = [args.source, args.output, *replacements.values(), *additions.values()]
            if any(same_file(args.inventory, path) for path in inputs_outputs):
                raise ValueError("inventory aliases an APK or payload")
        with zipfile.ZipFile(args.source) as source:
            if MANIFEST in replacements or RESOURCE_TABLE in replacements:
                raise ValueError("AndroidManifest.xml and resources.arsc are managed by the package identity arguments")
            manifest_data = source.read(MANIFEST)
            original_package = BinaryManifest(manifest_data).package_name()
            replacements[MANIFEST] = rewrite_manifest(
                manifest_data, args.package_name, args.label, launcher_class=args.launcher_class,
                application_class=args.application_class, remove_permissions=set(args.remove_permission),
            )
            replacements[RESOURCE_TABLE] = rewrite_resource_table(
                source.read(RESOURCE_TABLE), original_package, args.package_name,
            )
            if args.playerassets_updatable is not None:
                if PLAYERASSETS in replacements:
                    raise ValueError("playerassets.json was specified as a file and as an update override")
                replacements[PLAYERASSETS] = override_playerassets(
                    source.read(PLAYERASSETS), args.playerassets_updatable == "true",
                )
        entries = rebuild_apk(args.source, args.output, replacements=replacements, additions=additions)
        if args.inventory:
            args.inventory.parent.mkdir(parents=True, exist_ok=True)
            data = {"source": str(args.source.resolve()), "entries": entries}
            args.inventory.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote {args.output} ({len(entries)} entries, {args.output.stat().st_size} bytes)")
    except (ValueError, OSError, KeyError, zipfile.BadZipFile) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
