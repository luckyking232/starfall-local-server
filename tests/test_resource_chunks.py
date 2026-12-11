import hashlib
import importlib
import json
import os
from pathlib import Path
import subprocess
import sys

import pytest


ROOT = Path(__file__).resolve().parents[1]


def load_chunks_module():
    module_path = ROOT / "tools" / "resource_chunks.py"
    assert module_path.is_file(), "tools/resource_chunks.py has not been implemented"
    return importlib.import_module("tools.resource_chunks")


def test_roundtrip(tmp_path):
    module = load_chunks_module()
    source = tmp_path / "base.apk"
    source.write_bytes(bytes(range(251)) * 7)
    module.split_file(source, tmp_path / "parts", chunk_size=127)
    restored = module.restore_file(tmp_path / "parts/manifest.json", tmp_path / "restored.apk")
    assert restored.read_bytes() == source.read_bytes()


@pytest.mark.parametrize("size", [0, 14, 17])
def test_manifest_records_sizes_and_hashes(tmp_path, size):
    module = load_chunks_module()
    data = bytes(range(size))
    source = tmp_path / "base.apk"
    source.write_bytes(data)
    output_dir = tmp_path / "parts"

    manifest = module.split_file(source, output_dir, chunk_size=7)

    parts = [data[offset:offset + 7] for offset in range(0, size, 7)]
    assert manifest == {
        "schema": 1,
        "name": source.name,
        "size": size,
        "sha256": hashlib.sha256(data).hexdigest(),
        "chunkSize": 7,
        "parts": [
            {
                "path": f"part-{index:05d}.bin",
                "size": len(part),
                "sha256": hashlib.sha256(part).hexdigest(),
            }
            for index, part in enumerate(parts)
        ],
    }
    manifest_path = output_dir / "manifest.json"
    assert json.loads(manifest_path.read_text(encoding="utf-8")) == manifest
    for index, part in enumerate(manifest["parts"]):
        assert (output_dir / part["path"]).read_bytes() == parts[index]

    output = tmp_path / "restored.apk"
    output.write_bytes(b"previous contents")
    assert module.restore_file(manifest_path, output) == output
    assert output.read_bytes() == data


@pytest.fixture
def chunk_set(tmp_path):
    module = load_chunks_module()
    source = tmp_path / "base.apk"
    source.write_bytes(bytes(range(17)))
    output_dir = tmp_path / "parts"
    manifest = module.split_file(source, output_dir, chunk_size=7)
    return module, output_dir / "manifest.json", manifest


def write_manifest(manifest_path, manifest):
    manifest_path.write_text(json.dumps(manifest), encoding="utf-8")


def assert_restore_preserves_output(module, manifest_path, output, error, message):
    output.write_bytes(b"previous valid APK")
    original_files = set(output.parent.iterdir())

    with pytest.raises(error, match=message):
        module.restore_file(manifest_path, output)

    assert output.read_bytes() == b"previous valid APK"
    assert set(output.parent.iterdir()) == original_files


@pytest.mark.parametrize(
    ("failure", "error", "message"),
    [
        ("missing", FileNotFoundError, "part-00002"),
        ("corrupt", ValueError, "SHA-256"),
        ("truncated", ValueError, "size"),
        ("oversized", ValueError, "size"),
    ],
)
def test_bad_chunk_preserves_output(tmp_path, chunk_set, failure, error, message):
    module, manifest_path, manifest = chunk_set
    last_part = manifest_path.parent / manifest["parts"][-1]["path"]
    if failure == "missing":
        last_part.unlink()
    else:
        data = last_part.read_bytes()
        replacement = {"corrupt": b"?" * len(data), "truncated": data[:-1], "oversized": data + b"?"}
        last_part.write_bytes(replacement[failure])

    assert_restore_preserves_output(module, manifest_path, tmp_path / "restored.apk", error, message)


def test_wrong_full_digest_preserves_output(tmp_path, chunk_set):
    module, manifest_path, manifest = chunk_set
    manifest["sha256"] = "0" * 64
    write_manifest(manifest_path, manifest)

    assert_restore_preserves_output(
        module, manifest_path, tmp_path / "restored.apk", ValueError, "full SHA-256"
    )


@pytest.mark.parametrize("filename", ["../base.apk", r"..\base.apk", "/base.apk", r"C:\base.apk",
                                      "C:base.apk", "part-00000.bin:stream", "part-00000.bin."])
def test_rejects_unsafe_part_path(tmp_path, chunk_set, filename):
    module, manifest_path, manifest = chunk_set
    manifest["parts"][0]["path"] = filename
    write_manifest(manifest_path, manifest)

    assert_restore_preserves_output(
        module, manifest_path, tmp_path / "restored.apk", ValueError, "filename"
    )


@pytest.mark.parametrize("filename", ["part-00000.bin", "PART-00000.BIN"])
def test_rejects_duplicate_part_paths(tmp_path, chunk_set, filename):
    module, manifest_path, manifest = chunk_set
    manifest["parts"][1]["path"] = filename
    write_manifest(manifest_path, manifest)

    assert_restore_preserves_output(
        module, manifest_path, tmp_path / "restored.apk", ValueError, "duplicate"
    )


@pytest.mark.parametrize(
    ("field", "value"),
    [
        ("schema", True),
        ("schema", 1.0),
        ("schema", 2),
        ("size", True),
        ("size", -1),
        ("size", 16),
        ("size", 17.0),
        ("chunkSize", True),
        ("chunkSize", 0),
        ("chunkSize", 50 * 1024 * 1024 + 1),
        ("parts[0].size", True),
        ("parts[0].size", 0),
        ("parts[0].size", 8),
        ("parts[0].size", 7.0),
    ],
)
def test_rejects_invalid_manifest_numbers(tmp_path, chunk_set, field, value):
    module, manifest_path, manifest = chunk_set
    if field == "parts[0].size":
        manifest["parts"][0]["size"] = value
    else:
        manifest[field] = value
    write_manifest(manifest_path, manifest)

    assert_restore_preserves_output(
        module, manifest_path, tmp_path / "restored.apk", ValueError, field.rsplit(".", 1)[-1]
    )


@pytest.mark.parametrize("value", [0, -1, True, 1.5, 50 * 1024 * 1024 + 1])
def test_split_rejects_invalid_chunk_sizes(tmp_path, value):
    module = load_chunks_module()
    source = tmp_path / "base.apk"
    source.write_bytes(b"data")
    output_dir = tmp_path / "parts"

    with pytest.raises(ValueError, match="chunk"):
        module.split_file(source, output_dir, chunk_size=value)

    assert not output_dir.exists()


@pytest.mark.parametrize("upper_digest", ["full", "part"])
def test_rejects_uppercase_digest(tmp_path, chunk_set, upper_digest):
    module, manifest_path, manifest = chunk_set
    entry = manifest if upper_digest == "full" else manifest["parts"][0]
    entry["sha256"] = entry["sha256"].upper()
    write_manifest(manifest_path, manifest)

    assert_restore_preserves_output(
        module, manifest_path, tmp_path / "restored.apk", ValueError, "sha256"
    )


@pytest.mark.parametrize("kind", ["manifest", "part", "hardlink"])
def test_rejects_output_alias(tmp_path, chunk_set, kind):
    module, manifest_path, manifest = chunk_set
    output = manifest_path if kind == "manifest" else manifest_path.parent / manifest["parts"][0]["path"]
    if kind == "hardlink":
        alias = tmp_path / "alias.apk"
        try:
            os.link(output, alias)
        except PermissionError as error:
            if getattr(error, "winerror", None) == 5:
                pytest.skip("local Windows sandbox cannot create hard links")
            raise
        output = alias
    before = output.read_bytes()

    with pytest.raises(ValueError, match="aliases"):
        module.restore_file(manifest_path, output)

    assert output.read_bytes() == before


def test_rejects_part_symlink_to_another_directory(tmp_path, chunk_set):
    module, manifest_path, manifest = chunk_set
    last_part = manifest_path.parent / manifest["parts"][-1]["path"]
    outside = tmp_path / "outside.bin"
    last_part.rename(outside)
    try:
        last_part.symlink_to(outside)
    except OSError as error:
        if getattr(error, "winerror", None) == 1314:
            pytest.skip("local Windows account cannot create symbolic links")
        raise

    assert_restore_preserves_output(
        module, manifest_path, tmp_path / "restored.apk", ValueError, "symbolic link"
    )


def test_split_preserves_preexisting_part_on_collision(tmp_path):
    module = load_chunks_module()
    source = tmp_path / "base.apk"
    source.write_bytes(bytes(range(17)))
    output_dir = tmp_path / "parts"
    output_dir.mkdir()
    occupied = output_dir / "part-00002.bin"
    occupied.write_bytes(b"existing part")

    with pytest.raises(FileExistsError):
        module.split_file(source, output_dir, chunk_size=7)

    assert set(output_dir.iterdir()) == {occupied}
    assert occupied.read_bytes() == b"existing part"


@pytest.mark.parametrize("source_grows", [False, True], ids=["preflight", "streaming"])
def test_split_stops_writing_before_manifest_limit(tmp_path, monkeypatch, source_grows):
    module = load_chunks_module()
    monkeypatch.setattr(module, "MAX_MANIFEST_SIZE", 512)
    source = tmp_path / "base.apk"
    data = bytes(range(20))
    source.write_bytes(data[:1] if source_grows else data)
    output_dir = tmp_path / "parts"
    manifest_path = output_dir / "manifest.json"
    original_open = Path.open
    opened_parts = []

    def observe_open(path, *args, **kwargs):
        if source_grows and path == manifest_path:
            # Grow the real source file after split has completed its preflight.
            with original_open(source, "ab") as original:
                original.write(data[1:])
        if path.parent == output_dir and path.suffix == ".bin":
            opened_parts.append(path)
        return original_open(path, *args, **kwargs)

    monkeypatch.setattr(Path, "open", observe_open)

    with pytest.raises(ValueError, match="manifest exceeds the size limit"):
        module.split_file(source, output_dir, chunk_size=1)

    if source_grows:
        assert 0 < len(opened_parts) <= 3
        assert not list(output_dir.iterdir())
    else:
        assert not opened_parts
        assert not output_dir.exists()


def test_cli_roundtrip_with_nested_output(tmp_path):
    load_chunks_module()
    source = tmp_path / "base.apk"
    source.write_bytes(bytes(range(251)) * 8193)
    output_dir = tmp_path / "parts"
    output = tmp_path / "new" / "cache" / "restored.apk"
    command = [sys.executable, "-X", "utf8", "-B", "-m", "tools.resource_chunks"]

    subprocess.run(
        command + ["split", "--source", str(source), "--output-dir", str(output_dir)],
        cwd=ROOT,
        check=True,
    )
    manifest_path = output_dir / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    assert manifest["chunkSize"] == 50 * 1024 * 1024
    subprocess.run(
        command + ["restore", "--manifest", str(manifest_path), "--output", str(output)],
        cwd=ROOT,
        check=True,
    )
    assert output.read_bytes() == source.read_bytes()
