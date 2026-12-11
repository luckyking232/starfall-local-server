import json
from zipfile import ZipFile

from tools.offline_packager import package_full_offline


def test_package_full_offline_preserves_urls_and_embeds_all_assets(tmp_path):
    base = tmp_path / "base.apk"
    with ZipFile(base, "w") as archive:
        archive.writestr("AndroidManifest.xml", b"manifest")
        archive.writestr("assets/PlayerAssets/playerassets.json", json.dumps({
            "updatable": True,
            "updateInfoURL": "https://elpis.17995cdn.com/Android/UpdateInfo/updateinfo.json",
            "downloadURL": "https://elpis.17995cdn.com/Android/Bundles/",
        }))
        archive.writestr("assets/PlayerAssets/versions.json", b"old")
        archive.writestr("assets/PlayerAssets/old.bundle", b"old")
    mirror = tmp_path / "mirror"
    (mirror / "bundles").mkdir(parents=True)
    (mirror / "catalogs").mkdir()
    (mirror / "bundles" / ("a" * 32 + ".bundle")).write_bytes(b"bundle-a")
    (mirror / "bundles" / ("b" * 32 + ".bundle")).write_bytes(b"bundle-b")
    (mirror / "catalogs" / "Data.json").write_bytes(b"data-catalog")
    (mirror / "catalogs" / "Arts.json").write_bytes(b"arts-catalog")
    (mirror / "versions.json").write_text('{"timestamp":123,"data":[]}', encoding="utf-8")
    (mirror / "snapshot.json").write_text(json.dumps({
        "catalog_remote_names": {"Data": "data_hash.json", "Arts": "arts_hash.json"},
        "bundles": [],
    }), encoding="utf-8")

    output = tmp_path / "offline.apk"
    report = package_full_offline(base, mirror, output)

    assert report["bundles"] == 2
    with ZipFile(output) as archive:
        playerassets = json.loads(archive.read("assets/PlayerAssets/playerassets.json"))
        assert playerassets["updatable"] is False
        assert playerassets["updateInfoURL"] == "https://elpis.17995cdn.com/Android/UpdateInfo/updateinfo.json"
        assert playerassets["downloadURL"] == "https://elpis.17995cdn.com/Android/Bundles/"
        assert archive.read("assets/PlayerAssets/versions.json") == b'{"timestamp":123,"data":[]}'
        assert archive.read("assets/PlayerAssets/data_hash.json") == b"data-catalog"
        assert archive.read("assets/PlayerAssets/arts_hash.json") == b"arts-catalog"
        assert archive.read("assets/PlayerAssets/" + "a" * 32 + ".bundle") == b"bundle-a"
        assert archive.read("assets/PlayerAssets/" + "b" * 32 + ".bundle") == b"bundle-b"
        assert archive.read("assets/PlayerAssets/old.bundle") == b"old"


def test_package_full_offline_does_not_duplicate_embedded_bundles(tmp_path):
    base = tmp_path / "base.apk"
    with ZipFile(base, "w") as archive:
        archive.writestr("assets/PlayerAssets/old.bundle", b"old")
    mirror = tmp_path / "mirror"
    (mirror / "bundles").mkdir(parents=True)
    (mirror / "catalogs").mkdir()
    (mirror / "bundles" / "old.bundle").write_bytes(b"old")
    (mirror / "versions.json").write_text("{}", encoding="utf-8")
    (mirror / "snapshot.json").write_text('{"catalog_remote_names":{},"bundles":[]}', encoding="utf-8")

    report = package_full_offline(base, mirror, tmp_path / "offline.apk")

    assert report["skipped_duplicates"] == 1
    with ZipFile(tmp_path / "offline.apk") as archive:
        assert archive.namelist().count("assets/PlayerAssets/old.bundle") == 1
