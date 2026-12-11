import hashlib
import io
import json
import shutil
import subprocess
import zipfile

import pytest

from tools import build_packed as packed


def config(rows):
    return json.dumps({"packed": True, "splitMode": 1, "updatable": True,
                       "dataPath": "PlayerAssets", "data": rows}).encode()


def test_large_offsets_keep_exact_integers_and_the_original_video_entry():
    old = [{"key": "0" * 32, "offset": 32}, {"key": "1" * 32, "offset": 0}]
    new = {"2" * 32: 99}
    updated, total = packed.extend_offsets(config(old), 2**31 + 3, new)
    result = json.loads(updated)
    assert result["updatable"] is False
    assert result["packed"] is True
    assert result["splitMode"] == 1
    assert result["data"] == [*old, {"key": "2" * 32, "offset": 2**31 + 35}]
    assert total == 2**31 + 102
    with pytest.raises(ValueError, match="ZIP32"):
        packed.extend_offsets(config(old), 2**32 - 100, new)


def test_duplicate_packed_key_is_rejected():
    row = {"key": "0" * 32, "offset": 32}
    with pytest.raises(ValueError, match="duplicate"):
        packed.extend_offsets(config([row, row]), 50, {})
    with pytest.raises(ValueError, match="duplicate"):
        packed.extend_offsets(config([row]), 50, {row["key"]: 96})


def test_append_verifies_unityfs_prefix_and_the_input_digest():
    raw = b"x" * 32 + b"UnityFS\x00tail"
    output = io.BytesIO()
    size = len(raw)
    md5 = hashlib.md5(raw).hexdigest()
    info = packed.copy_payload(io.BytesIO(raw), output, size, md5, unityfs=True)
    assert output.getvalue() == raw
    assert info["sha256"] == hashlib.sha256(raw).hexdigest()
    with pytest.raises(ValueError, match="UnityFS"):
        packed.copy_payload(io.BytesIO(b"x" * size), io.BytesIO(), size, md5, unityfs=True)
    with pytest.raises(ValueError, match="MD5"):
        packed.copy_payload(io.BytesIO(raw), io.BytesIO(), size, "0" * 32, unityfs=True)


def test_first_entry_is_stored_at_128_and_preserves_original_payloads(tmp_path):
    input_path, output_path = [tmp_path / name for name in ("input.apk", "output.apk")]
    runtime = b"return 42"
    keep = {"classes.dex", "lib/arm64-v8a/libgame.so", "assets/PlayerAssets/raw.bundle"}
    with zipfile.ZipFile(input_path, "w") as output:
        output.writestr(packed.PACK_ASSET, b"original pack")
        for name in sorted(keep):
            output.writestr(name, (name + "\n").encode() * 40, compress_type=zipfile.ZIP_DEFLATED, compresslevel=0)
        output.writestr("assets/PlayerAssets/versions.json", b"old version")
        output.writestr("META-INF/MANIFEST.MF", b"old signature")
    video = "assets/PlayerAssets/raw.bundle"
    additions = {"assets/PlayerAssets/data_frozen.json": b"catalog"}
    replacements = {"assets/PlayerAssets/versions.json": b"frozen version", packed.PACK_ASSET: b"expanded pack"}
    packed.write_packed_zip(input_path, output_path, runtime, replacements, additions, {"META-INF/MANIFEST.MF"})
    assert packed.verify_runtime_entry(output_path, runtime) == 128
    with zipfile.ZipFile(input_path) as before, zipfile.ZipFile(output_path) as after:
        assert after.infolist()[0].filename == packed.RUNTIME_ASSET
        assert after.read(video) == before.read(video)
        assert after.read(next(iter(additions))) == b"catalog"
        assert after.read(next(iter(replacements))) == b"frozen version"
        assert max(after.infolist(), key=lambda entry: entry.header_offset).filename == packed.PACK_ASSET
        assert after.read(packed.PACK_ASSET) == b"expanded pack"
        with input_path.open("rb") as old_raw, output_path.open("rb") as new_raw:
            assert packed.build.compressed_digests(old_raw, before, keep) == packed.build.compressed_digests(new_raw, after, keep)
        assert "META-INF/MANIFEST.MF" not in after.namelist()


def test_login_stub_stays_in_the_textasset_slot():
    for length in (8, 97613, 1024 * 1024):
        stub = packed.login_stub(length)
        assert len(stub) == 193
        assert b"Application.dataPath" in stub
        assert b":sub(129)" in stub and str(length + 128).encode() in stub
    with pytest.raises(ValueError):
        packed.login_stub(0)


def test_runtime_position_survives_android_zipalign_and_signing(tmp_path):
    from test_package_apk import binary_xml

    sdk = packed.build.OFFLINE / "tools/vendor/android-sdk/build-tools/35.0.0"
    aligner = sdk / "zipalign.exe"
    signer = sdk / "lib/apksigner.jar"
    java = shutil.which("java")
    keytool = shutil.which("keytool")
    if not (aligner.exists() and signer.exists() and java and keytool):
        pytest.skip("Android 35.0.0 build-tools and JDK are required")

    original, unsigned, aligned, signed = [tmp_path / f"{stage}.apk" for stage in ("original", "unsigned", "aligned", "signed")]
    keys = tmp_path / "fixture.p12"
    runtime = b"return 42\n"
    with zipfile.ZipFile(original, "w") as archive:
        archive.writestr("AndroidManifest.xml", binary_xml(utf8=True))
        archive.writestr("classes.dex", b"test payload", compress_type=zipfile.ZIP_DEFLATED)
    packed.write_packed_zip(original, unsigned, runtime, {}, {}, set())

    def run(*arguments):
        result = subprocess.run(arguments, capture_output=True, text=True, check=False, errors="replace")
        assert result.returncode == 0, f"{result.stdout}\n{result.stderr}"

    run(str(aligner), "-f", "4", str(unsigned), str(aligned))
    assert packed.verify_runtime_entry(aligned, runtime) == 128
    run(keytool, "-genkeypair", "-alias", "fixture", "-keyalg", "RSA", "-keystore", str(keys),
        "-storetype", "PKCS12", "-storepass", "test-fixture", "-dname", "CN=Test Fixture", "-validity", "2")
    run(java, "-jar", str(signer), "sign", "--min-sdk-version", "23", "--ks", str(keys),
        "--ks-key-alias", "fixture", "--ks-pass", "pass:test-fixture", "--v1-signing-enabled", "true",
        "--v2-signing-enabled", "true", "--v3-signing-enabled", "true", "--out", str(signed), str(aligned))
    run(java, "-jar", str(signer), "verify", "--min-sdk-version", "23", str(signed))
    assert packed.verify_runtime_entry(signed, runtime) == 128
