import json
from zipfile import ZipFile

from tools.android_apk import (
    ORIGINAL_PACKAGE,
    create_original_apk,
    patch_manifest,
    prepare_decoded_directory,
    update_playerassets_urls,
    write_network_security_config,
)


def test_create_original_apk_preserves_entries_and_source(tmp_path):
    source = tmp_path / "base.zip"
    with ZipFile(source, "w") as archive:
        archive.writestr("base/AndroidManifest.xml", b"manifest")
        archive.writestr("base/assets/PlayerAssets/playerassets.json", b"{}")
        archive.writestr("base/classes.dex", b"dex")
    before = source.read_bytes()
    output = tmp_path / "original.apk"

    create_original_apk(source, output)

    assert source.read_bytes() == before
    with ZipFile(output) as archive:
        assert set(archive.namelist()) == {
            "AndroidManifest.xml",
            "assets/PlayerAssets/playerassets.json",
            "classes.dex",
        }
        assert archive.read("classes.dex") == b"dex"


def test_patch_manifest_replaces_package_and_is_idempotent(tmp_path):
    manifest = tmp_path / "AndroidManifest.xml"
    manifest.write_text(
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
        f'package="{ORIGINAL_PACKAGE}"><application android:theme="@style/AppTheme"></application></manifest>',
        encoding="utf-8",
    )

    patch_manifest(manifest, "cn.starfall.offline")
    patch_manifest(manifest, "cn.starfall.offline")
    text = manifest.read_text(encoding="utf-8")

    assert 'package="cn.starfall.offline"' in text
    assert ORIGINAL_PACKAGE not in text
    assert text.count("android:networkSecurityConfig") == 1
    assert text.count("android:usesCleartextTraffic") == 1
    assert 'android:usesCleartextTraffic="false"' in text


def test_update_playerassets_urls_uses_loopback_and_preserves_version(tmp_path):
    root = tmp_path
    target = root / "assets" / "PlayerAssets"
    target.mkdir(parents=True)
    (target / "playerassets.json").write_text(json.dumps({
        "version": "2.0.0",
        "updateInfoURL": "https://elpis.17995cdn.com/Android/UpdateInfo/updateinfo.json",
        "downloadURL": "https://elpis.17995cdn.com/Android/Bundles/",
    }), encoding="utf-8")

    update_playerassets_urls(root, "http://127.0.0.1:18080")
    result = json.loads((target / "playerassets.json").read_text(encoding="utf-8"))

    assert result["version"] == "2.0.0"
    assert result["updateInfoURL"] == "http://127.0.0.1:18080/Android/UpdateInfo/updateinfo.json"
    assert result["downloadURL"] == "http://127.0.0.1:18080/Android/Bundles/"


def test_network_security_config_is_loopback_only(tmp_path):
    write_network_security_config(tmp_path)
    config = (tmp_path / "res" / "xml" / "network_security_config.xml").read_text(encoding="utf-8")
    assert 'domain includeSubdomains="false">127.0.0.1</domain>' in config
    assert 'domain includeSubdomains="false">localhost</domain>' in config
    assert "trust-anchors" not in config
    assert "certificates" not in config
    assert 'cleartextTrafficPermitted="true"' in config


def test_prepare_decoded_directory_sets_independent_package_and_loopback(tmp_path):
    (tmp_path / "AndroidManifest.xml").write_text(
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
        f'package="{ORIGINAL_PACKAGE}"><application /></manifest>',
        encoding="utf-8",
    )
    playerassets = tmp_path / "assets" / "PlayerAssets"
    playerassets.mkdir(parents=True)
    (playerassets / "playerassets.json").write_text(json.dumps({
        "updateInfoURL": "https://old",
        "downloadURL": "https://old",
    }), encoding="utf-8")

    prepare_decoded_directory(tmp_path, package="cn.starfall.offline", local_origin="http://127.0.0.1:18080")

    manifest = (tmp_path / "AndroidManifest.xml").read_text(encoding="utf-8")
    assert 'package="cn.starfall.offline"' in manifest
    assert (tmp_path / "res" / "xml" / "network_security_config.xml").exists()


def test_deduplicate_apktool_unknown_preserves_unique_and_modified_files(tmp_path):
    from tools.android_apk import deduplicate_apktool_unknown

    pairs = {
        "assets/acginf.dat": (b"same", b"same"),
        "assets/PlayerAssets/playerassets.json": (b"original", b"modified"),
        "res/layout/old.xml": (b"compiled-xml", b"decoded-xml"),
        "res/drawable/same.png": (b"same", b"same"),
    }
    for relative, (original, decoded) in pairs.items():
        for prefix, payload in (("unknown", original), ("", decoded)):
            path = tmp_path / prefix / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(payload)
    unique = tmp_path / "unknown" / "res" / "mipmap" / "unique.png"
    unique.parent.mkdir(parents=True, exist_ok=True)
    unique.write_bytes(b"unique")

    report = deduplicate_apktool_unknown(tmp_path)

    assert report["removed"] == 4
    assert unique.exists()
    for relative in pairs:
        assert (tmp_path / relative).exists()
        assert not (tmp_path / "unknown" / relative).exists()


def test_deduplicate_apktool_unknown_rejects_unexpected_conflict(tmp_path):
    from tools.android_apk import deduplicate_apktool_unknown
    import pytest

    for prefix, payload in (("unknown", b"original"), ("", b"different")):
        path = tmp_path / prefix / "assets" / "important.dat"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(payload)

    with pytest.raises(ValueError, match="unknown/assets/important.dat"):
        deduplicate_apktool_unknown(tmp_path)


def test_resources_arsc_is_stored_uncompressed_without_changing_other_entries(tmp_path):
    from tools.android_apk import ensure_resources_arsc_uncompressed
    from zipfile import ZIP_DEFLATED, ZIP_STORED

    source = tmp_path / "source.apk"
    with ZipFile(source, "w", compression=ZIP_DEFLATED) as archive:
        archive.writestr("resources.arsc", b"resource-table")
        archive.writestr("classes.dex", b"dex")
        archive.writestr("assets/PlayerAssets/playerassets.json", b"{}")

    ensure_resources_arsc_uncompressed(source)

    with ZipFile(source) as archive:
        assert archive.getinfo("resources.arsc").compress_type == ZIP_STORED
        assert archive.read("resources.arsc") == b"resource-table"
        assert archive.read("classes.dex") == b"dex"
        assert archive.read("assets/PlayerAssets/playerassets.json") == b"{}"
