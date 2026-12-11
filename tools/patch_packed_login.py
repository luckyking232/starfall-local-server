"""Update the login script slot in the frozen UnityFS bundle."""

from __future__ import annotations

import argparse
import hashlib
import importlib
import json
import os
import struct
import sys
import tempfile
from pathlib import Path

import lz4.block


ORIGINAL_SHA256 = "a3b913d4c0c4ebdfdd6e620da794d679c73ddf9b6cbdeeec85d39b7acb512b7a"
PREFIX_SIZE = 32
SIZE_FIELDS = 64
METADATA_START = 160
ARCHIVE_FLAGS = 0x643
BLOCK_RECORD = struct.Struct(">IIH")
BLOCK_TABLE = 20
LOGIN_ASSET = "LoginScriptList.lua"


def _reference_tools():
    project = Path(__file__).resolve().parents[1]
    if not __package__ and str(project) not in sys.path:
        sys.path.insert(0, str(project))
    from tools import __path__ as tools_path

    # Use the sibling checkout's existing resource reader and UnityCN encoder.
    reference_path = str(project.parent / "starfall-offline" / "tools")
    if reference_path not in tools_path:
        tools_path.append(reference_path)
    return importlib.import_module("tools.original_lua_bundle")


def _compress(data: bytes) -> bytes:
    return lz4.block.compress(data, mode="high_compression", compression=12, store_size=False)


def _replace_compressed_block(original: bytes, ciphertext: bytes) -> bytes:
    """Rewrite the frozen layout's compressed size and copy other blocks as stored."""
    block_index = 122
    original_total, metadata_size, metadata_plain_size, flags = struct.unpack_from(">QIII", original, SIZE_FIELDS)
    if (original[PREFIX_SIZE:PREFIX_SIZE + 12] != b"UnityFS\0\0\0\0\x08"
            or original_total != len(original) - PREFIX_SIZE or flags != ARCHIVE_FLAGS):
        raise ValueError("unexpected frozen UnityFS header")

    metadata_end = METADATA_START + metadata_size
    metadata = bytearray(lz4.block.decompress(original[METADATA_START:metadata_end],
                                              uncompressed_size=metadata_plain_size))
    block_count, = struct.unpack_from(">I", metadata, BLOCK_TABLE - 4)
    if (len(metadata) != metadata_plain_size or metadata[:16] != bytes(16)
            or block_count <= block_index or BLOCK_TABLE + block_count * BLOCK_RECORD.size > len(metadata)):
        raise ValueError("unexpected frozen UnityFS block table")
    block_sizes = [BLOCK_RECORD.unpack_from(metadata, BLOCK_TABLE + index * BLOCK_RECORD.size)[1]
                   for index in range(block_count)]
    old_payload_start = (metadata_end + 15) & ~15
    if (old_payload_start + sum(block_sizes) != len(original)
            or any(original[metadata_end:old_payload_start])):
        raise ValueError("unexpected frozen UnityFS block boundaries")

    field = BLOCK_TABLE + block_index * BLOCK_RECORD.size + 4
    struct.pack_into(">I", metadata, field, len(ciphertext))
    encoded_metadata = _compress(metadata)
    new_metadata_end = METADATA_START + len(encoded_metadata)
    new_payload_start = (new_metadata_end + 15) & ~15
    previous = old_payload_start + sum(block_sizes[:block_index])
    following = previous + block_sizes[block_index]
    new_size = len(original) + new_payload_start - old_payload_start + len(ciphertext) - block_sizes[block_index]

    header = bytearray(original[:METADATA_START])
    struct.pack_into(">QI", header, SIZE_FIELDS, new_size - PREFIX_SIZE, len(encoded_metadata))
    return b"".join((header, encoded_metadata, bytes(new_payload_start - new_metadata_end),
                     original[old_payload_start:previous], ciphertext, original[following:]))


def _asset_snapshot(environment, reference):
    scripts = {}
    login = []
    for obj in environment.objects:
        if obj.type.name != "TextAsset":
            continue
        asset = obj.read()
        payload = reference.script_from_value(asset.m_Script)
        identity = (obj.assets_file.name, obj.path_id, asset.m_Name)
        if asset.m_Name == LOGIN_ASSET:
            login.append((identity, payload))
        else:
            scripts[identity] = hashlib.sha256(payload).hexdigest()
    if len(login) != 1:
        raise ValueError("frozen bundle must contain exactly one LoginScriptList.lua")
    return scripts, login[0]


def _write_output(output: Path, data: bytes) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=output.parent, prefix=".login-", delete=False) as stream:
        pending = Path(stream.name)
        try:
            stream.write(data)
            stream.close()
            os.replace(pending, output)
        finally:
            stream.close()
            pending.unlink(missing_ok=True)


def encode_packed_login(original: bytes, source: bytes) -> tuple[bytes, dict]:
    """Return a verified UnityFS bundle with a Lua snippet in the original slot."""
    if not source.strip() or len(source) > 193 or b"\0" in source or source.startswith(b"\x1bLua"):
        raise ValueError("login loader must be plain Lua source within 193 bytes")
    source.decode("utf-8")
    original_sha = hashlib.sha256(original).hexdigest()
    if original_sha != ORIGINAL_SHA256:
        raise ValueError("input does not match the frozen Lua bundle SHA-256")

    reference = _reference_tools()
    stub = source.ljust(reference.SCRIPT_LENGTH, b" ")
    old_environment = reference.load_environment(original)
    old_bundle = old_environment.file
    decryptor = old_bundle.decryptor
    if int(old_bundle.dataflags) != ARCHIVE_FLAGS or decryptor is None:
        raise ValueError("frozen UnityCN archive data flags or parameters are missing")
    encoded = original[reference.BLOCK_START:reference.BLOCK_END]
    compressed = decryptor.decrypt_block(encoded, reference.BLOCK_INDEX)
    plain = bytearray(lz4.block.decompress(bytes(compressed), uncompressed_size=reference.UNCOMPRESSED_BLOCK_SIZE))
    start = reference.SCRIPT_OFFSET
    end = start + reference.SCRIPT_LENGTH
    old_assets, old_login = _asset_snapshot(old_environment, reference)
    if bytes(plain[start:end]) != old_login[1] or not old_login[1].startswith(b"\x1bLua\0"):
        raise ValueError("original LoginScriptList.lua does not match the frozen script slot")
    plain[start:end] = stub

    compressed = _compress(plain)
    encoded = reference.encrypt_block(decryptor, compressed, reference.BLOCK_INDEX)
    patched = _replace_compressed_block(original, encoded)
    new_environment = reference.load_environment(patched)
    new_bundle = new_environment.file
    new_decryptor = new_bundle.decryptor
    if (new_bundle.dataflags != old_bundle.dataflags or new_decryptor is None
            or new_decryptor.index != decryptor.index or new_decryptor.substitute != decryptor.substitute):
        raise ValueError("UnityCN data flags or encryption parameters changed")
    new_assets, new_login = _asset_snapshot(new_environment, reference)
    if old_assets != new_assets or len(new_assets) != 13718:
        raise ValueError("another TextAsset changed during login bundle encoding")
    if new_login != (old_login[0], stub):
        raise ValueError("login script does not match the source after UnityPy readback")

    return patched, {
        "original_sha256": original_sha,
        "patched_sha256": hashlib.sha256(patched).hexdigest(),
        "original_bytes": len(original),
        "patched_bytes": len(patched),
        "block_index": reference.BLOCK_INDEX,
        "compressed_size": len(compressed),
        "unchanged_assets": len(new_assets),
        "dataflags": int(new_bundle.dataflags),
        "script": LOGIN_ASSET,
        "script_bytes": len(stub),
    }


def patch_packed_login(original: bytes, source: bytes, *, output: Path) -> dict:
    """Publish the verified login bundle atomically."""
    patched, report = encode_packed_login(original, source)
    _write_output(Path(output), patched)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--stub", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if args.output.resolve() in {args.input.resolve(), args.stub.resolve()}:
        parser.error("output must be separate from the source files")
    result = patch_packed_login(args.input.read_bytes(), args.stub.read_bytes(), output=args.output)
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
