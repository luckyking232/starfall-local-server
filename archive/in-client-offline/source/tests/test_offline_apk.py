from pathlib import Path
from zipfile import ZipFile

import pytest

from tools.offline_apk import configure_decoded, verify_runtime_apk


FACTORY = "starfall.OfflineComponentFactory"
MANIFEST = (
    '<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
    'package="cn.haoplay.game.and.elpis"><application '
    'android:appComponentFactory="androidx.core.app.CoreComponentFactory" '
    'android:name="com.ano.gshell.AnoApplication" /></manifest>'
)


def test_configure_decoded_only_replaces_factory_and_adds_files(tmp_path):
    (tmp_path / "AndroidManifest.xml").write_text(MANIFEST, encoding="utf-8")
    protected = tmp_path / "assets/PlayerAssets/playerassets.json"
    protected.parent.mkdir(parents=True)
    protected.write_bytes(b'{"updatable":true}')
    native = tmp_path / "input-liboffline.so"
    native.write_bytes(b"native-library")

    report = configure_decoded(tmp_path, native, Path("patches/android/smali"))

    assert report["factory"] == FACTORY
    assert 'android:appCategory="game"' not in (tmp_path / "AndroidManifest.xml").read_text(encoding="utf-8")
    assert f'android:appComponentFactory="{FACTORY}"' in (tmp_path / "AndroidManifest.xml").read_text(encoding="utf-8")
    assert protected.read_bytes() == b'{"updatable":true}'
    assert (tmp_path / "lib/arm64-v8a/liboffline.so").read_bytes() == b"native-library"
    assert (tmp_path / "smali_classes7/starfall/OfflineComponentFactory.smali").is_file()


def test_verify_runtime_apk_preserves_original_files_and_allows_only_entry_additions(tmp_path):
    base = tmp_path / "base.apk"
    output = tmp_path / "output.apk"
    with ZipFile(base, "w") as archive:
        archive.writestr("AndroidManifest.xml", b"original-manifest")
        archive.writestr("assets/PlayerAssets/playerassets.json", b"original-config")
        archive.writestr("lib/arm64-v8a/libil2cpp.so", b"original-library")
        archive.writestr("META-INF/2070.SF", b"old-signature")
    with ZipFile(output, "w") as archive:
        archive.writestr("AndroidManifest.xml", b"new-manifest")
        archive.writestr("assets/PlayerAssets/playerassets.json", b"original-config")
        archive.writestr("lib/arm64-v8a/libil2cpp.so", b"original-library")
        archive.writestr("classes7.dex", b"new-dex")
        archive.writestr("lib/arm64-v8a/liboffline.so", b"new-library")

    report = verify_runtime_apk(base, output)

    assert report["added"] == ["classes7.dex", "lib/arm64-v8a/liboffline.so"]
    assert report["changed"] == ["AndroidManifest.xml"]
    assert report["removed_signature_files"] == ["META-INF/2070.SF"]
    assert "assets/PlayerAssets/playerassets.json" in report["unchanged"]


def test_verify_runtime_apk_rejects_modified_original_asset(tmp_path):
    base = tmp_path / "base.apk"
    output = tmp_path / "output.apk"
    for path, payload in ((base, b"original"), (output, b"modified")):
        with ZipFile(path, "w") as archive:
            archive.writestr("AndroidManifest.xml", b"manifest")
            archive.writestr("assets/PlayerAssets/playerassets.json", payload)
            if path == output:
                archive.writestr("classes7.dex", b"new-dex")
                archive.writestr("lib/arm64-v8a/liboffline.so", b"new-library")

    with pytest.raises(ValueError, match="playerassets.json"):
        verify_runtime_apk(base, output)
