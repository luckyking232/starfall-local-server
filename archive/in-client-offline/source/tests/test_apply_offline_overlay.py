import json
from zipfile import ZipFile

from tools.offline_packager import apply_offline_overlay


def test_apply_offline_overlay_replaces_lua_and_data_without_touching_urls(tmp_path):
    original_hash = "a" * 32
    base = tmp_path / "base.apk"
    with ZipFile(base, "w") as archive:
        archive.writestr("assets/PlayerAssets/playerassets.json", json.dumps({
            "updatable": False,
            "updateInfoURL": "https://original",
            "downloadURL": "https://original",
        }))
        archive.writestr("assets/PlayerAssets/versions.json", json.dumps({
            "data": [{"name": "Data", "hash": "old", "size": 3}, {"name": "Arts", "hash": "arts", "size": 4}],
        }))
        archive.writestr(f"assets/PlayerAssets/{original_hash}.bundle", b"original")
        archive.writestr("assets/PlayerAssets/data_old.json", b"old")
        archive.writestr("assets/PlayerAssets/other.file", b"keep")
    overlay = tmp_path / "overlay"
    (overlay / "bundles").mkdir(parents=True)
    (overlay / "catalogs").mkdir()
    new_hash = "b" * 32
    (overlay / "bundles" / f"{new_hash}.bundle").write_bytes(b"patched")
    (overlay / "catalogs" / "data_new.json").write_bytes(b"new-data")
    (overlay / "offline-manifest.json").write_text(json.dumps({
        "original": {"bundle_hash": original_hash, "data_hash": "old"},
        "patched": {"bundle_hash": new_hash, "data_name": "data_new.json", "data_hash": "new-hash", "data_size": 8},
    }), encoding="utf-8")

    report = apply_offline_overlay(base, overlay, tmp_path / "offline.apk")

    assert report["bundle_hash"] == new_hash
    with ZipFile(tmp_path / "offline.apk") as archive:
        names = archive.namelist()
        assert f"assets/PlayerAssets/{original_hash}.bundle" not in names
        assert "assets/PlayerAssets/data_old.json" not in names
        assert archive.read(f"assets/PlayerAssets/{new_hash}.bundle") == b"patched"
        assert archive.read("assets/PlayerAssets/data_new.json") == b"new-data"
        assert archive.read("assets/PlayerAssets/other.file") == b"keep"
        versions = json.loads(archive.read("assets/PlayerAssets/versions.json"))
        assert versions["data"][0] == {"name": "Data", "hash": "new-hash", "size": 8}
        assert versions["data"][1] == {"name": "Arts", "hash": "arts", "size": 4}
        playerassets = json.loads(archive.read("assets/PlayerAssets/playerassets.json"))
        assert playerassets["updateInfoURL"] == "https://original"
        assert playerassets["downloadURL"] == "https://original"


def test_align_resources_arsc_data_uses_four_byte_data_offset(tmp_path):
    from tools.offline_packager import align_resources_arsc_data

    source = tmp_path / "source.apk"
    with ZipFile(source, "w") as archive:
        archive.writestr("a", b"a")
        archive.writestr("resources.arsc", b"table")

    align_resources_arsc_data(source)

    with ZipFile(source) as archive:
        info = archive.getinfo("resources.arsc")
        data_offset = info.header_offset + 30 + len(info.filename.encode("utf-8")) + len(info.extra)
        assert data_offset % 4 == 0
        assert archive.read("resources.arsc") == b"table"
