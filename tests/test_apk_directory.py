import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import zipfile
import zlib

import pytest


VOLUME = "assets/PlayerAssets/playerassets.assets"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def md5(data):
    return hashlib.md5(data, usedforsecurity=False).hexdigest()


def fixture_zip(entries, *, level=9):
    """Build the oracle independently, including different local/central extra bytes."""
    archive = bytearray(b"prefix")
    central = []
    offsets = {}
    for name, method, data in entries:
        encoded = name.encode("utf-8")
        if method == zipfile.ZIP_DEFLATED:
            compressor = zlib.compressobj(level, wbits=-15)
            packed = compressor.compress(data) + compressor.flush()
        else:
            packed = data
        crc = zlib.crc32(data)
        extra = b"\xef\xbe\x02\x00\xa1\xa2"
        central_extra = b"\xfc\xde\x01\x00\x83"
        comment = b"entry comment"
        archive.extend(b"\x00\xff\x00")
        central.append(struct.pack("<4s6H3I5H2I", b"PK\x01\x02", 20, 20, 2048, method, 654, 22578,
                                   crc, len(packed), len(data), len(encoded), len(central_extra), len(comment),
                                   0, 0, 0, len(archive)) + encoded + central_extra + comment)
        archive.extend(struct.pack("<4s5H3I2H", b"PK\x03\x04", 20, 2048, method, 654, 22578,
                                   crc, len(packed), len(data), len(encoded), len(extra)) + encoded + extra)
        offsets[name] = len(archive)
        archive.extend(packed)
    archive.extend(b"\x00tail metadata\x00")
    tail_offset = len(archive)
    records = b"".join(reversed(central))
    comment = b"original archive comment"
    archive.extend(records)
    archive.extend(struct.pack("<4s4H2IH", b"PK\x05\x06", 0, 0, len(central), len(central), len(records),
                               tail_offset, len(comment)) + comment)
    return bytes(archive), offsets


def sample_bundle(seed):
    prefix = bytes(range(seed, seed + 32))
    data = bytes([seed]) * 39
    strings = b"5.x.x\0fixture-version\0"
    length = 12 + len(strings) + 8 + len(data)
    return prefix + b"UnityFS\0" + struct.pack(">I", 8) + strings + struct.pack(">Q", length) + data


@pytest.fixture
def miniature(tmp_path, monkeypatch):
    from tools import resource_reader

    first, second = sample_bundle(3), sample_bundle(37)
    video = b"\x00\x00\x00\x10ftypfixture test video"
    bundle_ids = [md5(data) for data in (first, second, video)]
    catalog = json.dumps([[key, len(data), name] for key, data, name in zip(
        bundle_ids, (first, second, video), ("original/name/first", "second.bundle", "named video"), strict=True,
    )]).encode()

    def decode_fixture_catalog(data, category):
        return resource_reader.CatalogInfo(tuple(resource_reader.BundleInfo(category, name, key, size)
                                                 for key, size, name in json.loads(data)), 0)

    # Only the Unity serialization is substituted. The fixture still exercises its original index,
    # catalog checksum, stored volume, bundle boundaries and independent full-APK oracle.
    monkeypatch.setattr(resource_reader, "read_catalog_bytes", decode_fixture_catalog)
    versions = json.dumps({"data": [{"name": "Test", "hash": md5(catalog), "size": len(catalog)}]}).encode()
    offsets = json.dumps({"data": [{"key": key, "offset": offset} for key, offset in zip(
        reversed(bundle_ids), (0, len(first) + 32, 32), strict=True,
    )]}).encode()
    data, _ = fixture_zip([
        ("readme.bin", zipfile.ZIP_DEFLATED, b"red green blue\0" * 200),
        ("assets/PlayerAssets/versions.json", zipfile.ZIP_DEFLATED, versions),
        ("assets/PlayerAssets/playerassets.json", zipfile.ZIP_DEFLATED, offsets),
        (f"assets/PlayerAssets/test_{md5(catalog)}.json", zipfile.ZIP_STORED, catalog),
        (VOLUME, zipfile.ZIP_STORED, first + second),
        (f"assets/PlayerAssets/{bundle_ids[2]}.bundle", zipfile.ZIP_STORED, video),
        ("lib/nested/empty", zipfile.ZIP_STORED, b""),
    ])
    source = tmp_path / "original.apk"
    source.write_bytes(data)
    return source, data, {key: payload for key, payload in zip(bundle_ids[:2], (first, second), strict=True)}


def export_fixture(tmp_path, miniature):
    from tools import apk_directory

    source, oracle, _ = miniature
    identity = (len(oracle), sha(oracle))
    output = tmp_path / "tree"
    apk_directory.export_apk(source, output, expected_identity=identity)
    return apk_directory, output / "manifest.json", identity


def test_cli_exposes_directory_commands():
    result = subprocess.run([sys.executable, "-m", "tools.apk_directory", "--help"], capture_output=True, text=True)
    assert result.returncode == 0, result.stderr
    assert "{export,restore}" in result.stdout


def test_exact_roundtrip_from_real_logical_files_without_original(tmp_path, miniature):
    apk_directory, manifest, identity = export_fixture(tmp_path, miniature)
    source, oracle, bundles = miniature
    source.unlink()
    rows = apk_directory.input_inventory(manifest)
    assert rows == {path.relative_to(manifest.parent).as_posix(): (path.stat().st_size, sha(path.read_bytes()))
                    for path in manifest.parent.rglob("*") if path.is_file() and path != manifest}
    assert set(path for path in rows if path.startswith("metadata/")) == {
        "metadata/local-header-records.bin", "metadata/signing-and-central-directory.bin",
    }
    assert f"apk/{VOLUME}" not in rows
    for key, data in bundles.items():
        assert (manifest.parent / "bundles" / key[:2] / f"{key}.bundle").read_bytes() == data
    parsed = apk_directory.read_manifest(manifest)
    assert parsed["format"] == "apk-directory-v1"
    assert [row["catalogName"] for row in parsed["bundleVolume"]["bundles"]] == [
        "original/name/first", "second.bundle",
    ]
    assert apk_directory.verify_directory(manifest, expected_identity=identity) == parsed
    rebuilt = tmp_path / "rebuilt.apk"
    apk_directory.restore_apk(manifest, rebuilt, expected_identity=identity)
    assert rebuilt.read_bytes() == oracle


@pytest.mark.parametrize("path", ["/outside", "C:/outside", "apk/../outside", "apk//x", "apk/./x", "apk\\x",
                                  "apk/NUL.txt", "apk/name.", "apk/name ", "apk/README.bin", "APK/other"])
def test_manifest_rejects_malformed_and_aliased_paths(tmp_path, miniature, path):
    apk_directory, manifest, _ = export_fixture(tmp_path, miniature)
    value = json.loads(manifest.read_bytes())
    value["files"][-1]["path"] = path
    manifest.write_text(json.dumps(value), encoding="utf-8")
    with pytest.raises(ValueError, match="path|alias"):
        apk_directory.read_manifest(manifest)


@pytest.mark.parametrize("damage", ["missing", "extra", "corrupt", "redirect"])
def test_restore_rejects_bad_inputs_without_publishing_output(tmp_path, miniature, damage):
    apk_directory, manifest, identity = export_fixture(tmp_path, miniature)
    target = manifest.parent / "apk/lib/nested/empty"
    if damage == "missing":
        target.unlink()
    elif damage == "extra":
        target.with_name("extra").write_bytes(b"unlisted")
    elif damage == "corrupt":
        target.write_bytes(b"corrupt")
    else:
        destination = tmp_path / "destination"
        destination.mkdir()
        (destination / target.name).write_bytes(b"")
        target.unlink()
        target.parent.rmdir()
        try:
            if os.name == "nt":
                import _winapi

                _winapi.CreateJunction(str(destination), str(target.parent))
            else:
                target.parent.symlink_to(destination, target_is_directory=True)
        except PermissionError:
            pytest.skip("this environment cannot create directory redirects")
    rebuilt = tmp_path / "rebuilt.apk"
    with pytest.raises(ValueError, match="missing|unlisted|mismatch|redirect"):
        apk_directory.restore_apk(manifest, rebuilt, expected_identity=identity)
    assert not rebuilt.exists()
    assert not list(tmp_path.glob(".apk-directory-*"))


@pytest.mark.parametrize(("field", "bad"), [("size", True), ("size", -1), ("size", 2**32),
                                           ("dataOffset", -1), ("headerOffset", 2**48),
                                           ("compressedSize", 2**32), ("dataOffset", 0)])
def test_manifest_rejects_invalid_layout_types_and_bounds(tmp_path, miniature, field, bad):
    apk_directory, manifest, _ = export_fixture(tmp_path, miniature)
    value = json.loads(manifest.read_bytes())
    value["entries"][0][field] = bad
    manifest.write_text(json.dumps(value), encoding="utf-8")
    with pytest.raises(ValueError, match="integer|offset|layout"):
        apk_directory.read_manifest(manifest)


@pytest.mark.parametrize("which", ["localHeaders", "tail"])
def test_container_bytes_must_describe_the_layout(tmp_path, miniature, which):
    apk_directory, manifest, identity = export_fixture(tmp_path, miniature)
    value = json.loads(manifest.read_bytes())
    path = value["metadata"][which]
    data = (manifest.parent / path).read_bytes()
    altered = data.replace(b"PK\x03\x04" if which == "localHeaders" else b"PK\x01\x02", b"BAD!", 1)
    assert data != altered
    (manifest.parent / path).write_bytes(altered)
    next(row for row in value["files"] if row["path"] == path)["sha256"] = sha(altered)
    manifest.write_text(json.dumps(value), encoding="utf-8")
    with pytest.raises(ValueError, match="local header|central directory"):
        apk_directory.verify_directory(manifest, expected_identity=identity)


def test_output_must_remain_outside_the_input_tree(tmp_path, miniature):
    apk_directory, manifest, identity = export_fixture(tmp_path, miniature)
    with pytest.raises(ValueError, match="overlap|outside"):
        apk_directory.restore_apk(manifest, manifest.parent / "new" / "apk", expected_identity=identity)
    assert not (manifest.parent / "new").exists()


def windows_alias(path, spelling):
    if spelling == "extended prefix":
        alias = Path("\\\\?\\" + str(path))
    else:
        alias = path.with_name(path.name + {"trailing dot": ".", "trailing space": " "}[spelling])
    assert alias.samefile(path), f"expected a real Windows alias for {path}"
    return alias


@pytest.mark.skipif(os.name != "nt", reason="uses Windows path aliases")
@pytest.mark.parametrize("spelling", ["trailing dot", "trailing space", "extended prefix"])
def test_restore_rejects_windows_alias_of_input_ancestor(tmp_path, miniature, spelling):
    apk_directory, manifest, identity = export_fixture(tmp_path, miniature)
    tree = manifest.parent
    alias = windows_alias(tree, spelling)
    original_paths = set(tree.rglob("*"))
    with pytest.raises(ValueError, match="overlap|outside"):
        apk_directory.restore_apk(manifest, alias / "overlap.apk", expected_identity=identity)
    assert set(tree.rglob("*")) == original_paths


@pytest.mark.skipif(os.name != "nt", reason="uses Windows path aliases")
def test_export_rejects_windows_alias_of_source_ancestor(tmp_path):
    from tools import apk_directory

    folder = tmp_path / "existing"
    folder.mkdir()
    source = folder / "base.apk"
    data, _ = fixture_zip([("payload", zipfile.ZIP_STORED, b"fixture")])
    source.write_bytes(data)
    with pytest.raises(ValueError, match="overlap"):
        apk_directory.export_apk(source, windows_alias(folder, "extended prefix"))
    assert list(folder.iterdir()) == [source]


def test_restore_rejects_output_hardlink_to_input(tmp_path, miniature):
    apk_directory, manifest, identity = export_fixture(tmp_path, miniature)
    alias = tmp_path / "hardlink.apk"
    try:
        os.link(manifest, alias)
    except PermissionError:
        pytest.skip("this environment cannot create hard links")
    with pytest.raises((FileExistsError, ValueError), match="alias|overlap|already exists"):
        apk_directory.restore_apk(manifest, alias, expected_identity=identity)
    assert alias.samefile(manifest)


def test_restore_refuses_existing_unrelated_output_with_valid_inputs(tmp_path, miniature):
    apk_directory, manifest, identity = export_fixture(tmp_path, miniature)
    output = tmp_path / "documentation.apk"
    output.write_bytes(b"unrelated output")
    with pytest.raises((ValueError, FileExistsError), match="already exists"):
        apk_directory.restore_apk(manifest, output, expected_identity=identity)
    assert output.read_bytes() == b"unrelated output"


def test_restore_does_not_overwrite_an_output_created_during_replay(tmp_path, miniature, monkeypatch):
    apk_directory, manifest, identity = export_fixture(tmp_path, miniature)
    output = tmp_path / "restored.apk"
    replay = apk_directory._replay

    def replay_with_concurrent_writer(*args, **kwargs):
        replay(*args, **kwargs)
        output.write_bytes(b"written by another process")

    monkeypatch.setattr(apk_directory, "_replay", replay_with_concurrent_writer)
    with pytest.raises((ValueError, FileExistsError)):
        apk_directory.restore_apk(manifest, output, expected_identity=identity)
    assert output.read_bytes() == b"written by another process"


def test_export_does_not_replace_a_directory_created_during_the_publish_step(tmp_path, miniature, monkeypatch):
    from tools import apk_directory

    source, oracle, _ = miniature
    output = tmp_path / "export"
    rename, mkdir = Path.rename, Path.mkdir
    competing_identity = None

    def competing_mkdir(self, *args, **kwargs):
        nonlocal competing_identity
        if self == output:
            mkdir(output)
            competing_identity = output.stat()
        return mkdir(self, *args, **kwargs)

    def competing_rename(self, target):
        nonlocal competing_identity
        if target == output:
            mkdir(output)
            competing_identity = output.stat()
        return rename(self, target)

    monkeypatch.setattr(Path, "mkdir", competing_mkdir)
    monkeypatch.setattr(Path, "rename", competing_rename)
    with pytest.raises(FileExistsError):
        apk_directory.export_apk(source, output, expected_identity=(len(oracle), sha(oracle)))
    assert os.path.samestat(output.stat(), competing_identity)
    assert not list(output.iterdir())


@pytest.mark.parametrize("mutation", ["name", "category", "video name", "drop video"])
def test_verify_checks_manifest_mapping_against_original_catalog(tmp_path, miniature, mutation):
    apk_directory, manifest, identity = export_fixture(tmp_path, miniature)
    value = json.loads(manifest.read_bytes())
    volume = value["bundleVolume"]
    if mutation == "name":
        volume["bundles"][0]["catalogName"] = "invented name"
    elif mutation == "category":
        volume["bundles"][0]["category"] = "InventedCategory"
    elif mutation == "video name":
        volume["externalVideos"][0]["catalogName"] = "invented video"
    else:
        volume["externalVideos"].clear()
    manifest.write_text(json.dumps(value), encoding="utf-8")
    with pytest.raises(ValueError, match="original.*catalog|original.*index"):
        apk_directory.verify_directory(manifest, expected_identity=identity)
    restored = tmp_path / "restored.apk"
    with pytest.raises(ValueError, match="original.*catalog|original.*index"):
        apk_directory.restore_apk(manifest, restored, expected_identity=identity)
    assert not restored.exists()


def test_corrupt_deflate_stream_is_rejected_before_publication(tmp_path):
    from tools import apk_directory

    data, offsets = fixture_zip([("bad", zipfile.ZIP_DEFLATED, b"valid certain payload" * 16)])
    data = bytearray(data)
    data[offsets["bad"]] = 0xff  # BTYPE=3 is reserved by Deflate.
    source = tmp_path / "broken.apk"
    source.write_bytes(data)
    output = tmp_path / "out"
    with pytest.raises(ValueError, match="bad.*[Dd]eflate"):
        apk_directory.export_apk(source, output, expected_identity=(len(data), sha(data)))
    assert not output.exists()


def test_incompatible_deflate_reports_actual_runtime_and_preserves_output(tmp_path):
    from tools import apk_directory

    data, _ = fixture_zip([("test", zipfile.ZIP_DEFLATED, b"compressible\n" * 100)], level=0)
    source = tmp_path / "incompatible.apk"
    source.write_bytes(data)
    output = tmp_path / "out"
    with pytest.raises(ValueError, match=f"[Dd]eflate.*zlib.*{zlib.ZLIB_RUNTIME_VERSION}"):
        apk_directory.export_apk(source, output, expected_identity=(len(data), sha(data)))
    assert not output.exists()


def test_manifest_cannot_omit_bundle_volume_field(tmp_path):
    from tools import apk_directory

    data, _ = fixture_zip([("raw", zipfile.ZIP_STORED, b"fixture payload")])
    source = tmp_path / "base.apk"
    source.write_bytes(data)
    tree = tmp_path / "tree"
    value = apk_directory.export_apk(source, tree)
    manifest = tree / "manifest.json"
    del value["bundleVolume"]
    manifest.write_text(json.dumps(value), encoding="utf-8")
    with pytest.raises(ValueError, match="bundle volume"):
        apk_directory.read_manifest(manifest)
