import hashlib
import struct
import subprocess
import sys
from pathlib import Path

import lz4.block
import pytest


ORIGINAL_SHA256 = "a3b913d4c0c4ebdfdd6e620da794d679c73ddf9b6cbdeeec85d39b7acb512b7a"
ORIGINAL = (Path(__file__).resolve().parents[2] / "starfall-offline" / "build" / "device-staging-cdn"
            / "Bundles" / "a3823a6ad7a5012068c80df2e86ebe11.bundle")
SOURCE = b"load(io.open(Application.dataPath):read(28729):sub(129))()"


def align16(offset):
    return (offset + 15) // 16 * 16


def read_blocks(raw):
    total_size, compressed_size, uncompressed_size, flags = struct.unpack_from(">QIII", raw, 64)
    assert total_size + 32 == len(raw)
    assert flags == 0x643
    metadata_end = 160 + compressed_size
    metadata = lz4.block.decompress(raw[160:metadata_end], uncompressed_size=uncompressed_size)
    block_count, = struct.unpack_from(">I", metadata, 16)
    offset = align16(metadata_end)
    blocks = []
    for index in range(block_count):
        _, length, _ = struct.unpack_from(">IIH", metadata, 20 + index * 10)
        blocks.append(raw[offset:offset + length])
        offset += length
    assert offset == len(raw)
    return blocks, metadata


def miniature_bundle():
    blocks = [bytes([index]) * (2 + index % 5) for index in range(160)]
    metadata = b"\0" * 16 + struct.pack(">I", len(blocks))
    metadata += b"".join(struct.pack(">IIH", 131072, len(block), 0x103) for block in blocks)
    metadata += struct.pack(">IQQI", 1, 0, 131072 * len(blocks), 0) + b"fixture\0"
    compressed_metadata = lz4.block.compress(metadata, store_size=False)
    prefix = bytes(range(32))
    header = b"UnityFS\0" + struct.pack(">I", 8) + b"5.x.x\0" + b"2021.3.32f1c1\0"
    payload_start = align16(160 + len(compressed_metadata))
    payload = b"".join(blocks)
    header += struct.pack(">QIII", payload_start + len(payload) - 32, len(compressed_metadata), len(metadata), 0x643)
    original_parameters = bytes(range(76))
    padding = bytes(payload_start - 160 - len(compressed_metadata))
    return prefix + header + original_parameters + compressed_metadata + padding + payload


def test_rewrite_updates_both_lengths_and_copies_all_other_ciphertext():
    from tools.patch_packed_login import _replace_compressed_block

    raw = miniature_bundle()
    before, old_metadata = read_blocks(raw)
    replacement = b"changed ciphertext length" * 2
    patched = _replace_compressed_block(raw, replacement)
    after, new_metadata = read_blocks(patched)

    assert before[122] != after[122] == replacement
    assert before[:122] == after[:122]
    assert before[123:] == after[123:]
    assert raw[:64] == patched[:64]
    assert raw[76:160] == patched[76:160]
    assert struct.unpack_from(">I", raw, 72) != struct.unpack_from(">I", patched, 72)
    field = 20 + 122 * 10 + 4
    assert new_metadata == old_metadata[:field] + struct.pack(">I", len(replacement)) + old_metadata[field + 4:]


def test_wrong_bundle_and_oversized_script_preserve_target(tmp_path):
    from tools.patch_packed_login import patch_packed_login

    target = tmp_path / "candidate.bundle"
    target.write_bytes(b"existing output")
    with pytest.raises(ValueError, match="193"):
        patch_packed_login(miniature_bundle(), b"x" * 194, output=target)
    with pytest.raises(ValueError, match="SHA-256"):
        patch_packed_login(miniature_bundle(), SOURCE, output=target)
    assert target.read_bytes() == b"existing output"


@pytest.mark.skipif(not ORIGINAL.is_file(), reason="the frozen source bundle is not present")
def test_round_trip_frozen_bundle_with_longer_compressed_block(tmp_path):
    from tools.patch_packed_login import patch_packed_login

    pytest.importorskip("UnityPy")
    original = ORIGINAL.read_bytes()
    assert hashlib.sha256(original).hexdigest() == ORIGINAL_SHA256
    target = tmp_path / "candidate.bundle"
    target.write_bytes(b"prior output")
    result = patch_packed_login(original, SOURCE, output=target)
    patched = target.read_bytes()
    old_blocks, old_metadata = read_blocks(original)
    new_blocks, new_metadata = read_blocks(patched)

    assert patched[:32] == original[:32]
    assert patched[76:160] == original[76:160]
    assert new_blocks[:122] == old_blocks[:122]
    assert new_blocks[123:] == old_blocks[123:]
    assert len(new_blocks[122]) > len(old_blocks[122]) == 40806
    field = 20 + 122 * 10 + 4
    assert new_metadata == old_metadata[:field] + struct.pack(">I", len(new_blocks[122])) + old_metadata[field + 4:]
    assert result["patched_bytes"] == len(patched)
    assert result["patched_sha256"] == hashlib.sha256(patched).hexdigest()
    assert result["unchanged_assets"] == 13718


@pytest.mark.skipif(not ORIGINAL.is_file(), reason="the frozen source bundle is not present")
def test_direct_patcher_script_works_outside_the_repository(tmp_path):
    pytest.importorskip("UnityPy")
    script = Path(__file__).resolve().parents[1] / "tools/patch_packed_login.py"
    stub = tmp_path / "stub.lua"
    stub.write_bytes(SOURCE)
    output = tmp_path / "candidate.bundle"

    result = subprocess.run([sys.executable, "-B", str(script), "--input", str(ORIGINAL),
                             "--stub", str(stub), "--output", str(output)],
                            cwd=tmp_path, capture_output=True, text=True, check=False)

    assert result.returncode == 0, result.stderr
    assert output.read_bytes()[:32] == ORIGINAL.read_bytes()[:32]
