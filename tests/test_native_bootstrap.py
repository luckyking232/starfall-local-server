from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import zipfile

import pytest

from tools.build_host import android_sdk, sdk_executable
from tools.project_inputs import APK_NAME, CACHE_ROOT
from tools.toolchain import java_command


ROOT = Path(__file__).resolve().parents[1]
PROBE_PACKAGE = "dev.fallstar.standalone"
PROBE_LABEL = "星落单机版"
UNITY = "com.unity3d.player.UnityPlayerActivity"
ORIGINAL_APK = CACHE_ROOT / APK_NAME


def run(*command):
    result = subprocess.run([str(arg) for arg in command], cwd=ROOT, capture_output=True,
                            encoding="utf-8", errors="replace", check=False)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def elements(apk, data):
    document = apk.BinaryManifest(data)
    stack = []
    for node in document.chunks:
        kind, _, _ = apk.chunk_header(node)
        if kind == apk.START_ELEMENT:
            tag, offsets = document.fields(node)
            attrs = {key: document.string_at(node, offset) for key, offset in offsets.items()}
            typed = {key: apk.ATTRIBUTE.unpack_from(node, offset)[-2:] for key, offset in offsets.items()}
            stack.append((tag, attrs, typed))
            yield tuple(stack)
        elif kind == apk.END_ELEMENT:
            stack.pop()
    assert not stack


@pytest.fixture
def original_archive(tmp_path):
    sdk = android_sdk()
    if sdk is None:
        pytest.skip("Android SDK 35 aapt2 and android.jar required")
    android = sdk / "platforms/android-35/android.jar"
    aapt = sdk_executable(sdk / "build-tools/35.0.0", "aapt2")
    if not (aapt.is_file() and android.is_file()):
        pytest.skip("Android SDK 35 aapt2 and android.jar required")
    manifest = tmp_path / "AndroidManifest.xml"
    manifest.write_text(f"""
        <manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.original.game">
            <uses-permission android:name="android.permission.INTERNET"/>
            <uses-permission android:name="android.permission.VIBRATE"/>
            <uses-permission-sdk-23 android:name="android.permission.READ_PHONE_STATE"/>
            <application android:name=".AnoApplication" android:label="Original"
                         android:appComponentFactory=".OriginalFactory" android:extractNativeLibs="true">
                <activity android:name="{UNITY}" android:exported="false"/>
                <activity-alias android:name=".Launcher" android:targetActivity="{UNITY}" android:exported="true">
                    <intent-filter>
                        <action android:name="android.intent.action.MAIN"/>
                        <category android:name="android.intent.category.LAUNCHER"/>
                    </intent-filter>
                    <intent-filter>
                        <action android:name="android.intent.action.VIEW"/>
                        <category android:name="android.intent.category.DEFAULT"/>
                    </intent-filter>
                </activity-alias>
                <service android:name=".SyncService" android:exported="false"/>
                <receiver android:name=".StateReceiver" android:exported="false"/>
                <provider android:name=".GameProvider" android:authorities="com.original.game.provider"
                          android:exported="false"/>
            </application>
        </manifest>
    """, encoding="utf-8")
    output = tmp_path / "original.apk"
    run(aapt, "link", "-I", android, "--manifest", manifest,
        "--min-sdk-version", "22", "--target-sdk-version", "31", "-o", output)
    return output, aapt


def test_native_launcher_is_installed_by_binary_manifest(original_archive, tmp_path, monkeypatch):
    monkeypatch.syspath_prepend(str(ROOT / "tools"))
    import package_apk as apk
    from native_manifest import rewrite_native_manifest

    original, aapt = original_archive
    with zipfile.ZipFile(original) as archive:
        source = archive.read(apk.MANIFEST)
    types_before = apk.ANDROID_ATTRS.copy()
    candidate = rewrite_native_manifest(source, PROBE_PACKAGE, PROBE_LABEL)
    assert apk.ANDROID_ATTRS == types_before
    assert candidate == rewrite_native_manifest(source, PROBE_PACKAGE, PROBE_LABEL)
    root = apk.BinaryManifest(candidate)
    assert root.package_name() == PROBE_PACKAGE
    manifest = list(elements(apk, candidate))
    name = (apk.ANDROID, "name")
    value = (apk.ANDROID, "value")
    application = next(stack[-1][1] for stack in manifest if stack[-1][0] == "application")
    assert application[name] == "com.original.game.AnoApplication"
    assert application[(apk.ANDROID, "appComponentFactory")] == "com.original.game.OriginalFactory"
    assert application[(apk.ANDROID, "label")] == PROBE_LABEL
    original_components = {UNITY, "com.original.game.Launcher", "com.original.game.GameProvider",
                           "com.original.game.SyncService", "com.original.game.StateReceiver"}
    assert {stack[-1][1][name] for stack in manifest if stack[-1][0] in apk.COMPONENTS - {"application"}} == (
        original_components | {"android.app.NativeActivity"}
    )
    provider = next(stack[-1][1] for stack in manifest if stack[-1][0] == "provider")
    assert provider[(apk.ANDROID, "authorities")] == PROBE_PACKAGE + ".provider"
    permissions = {stack[-1][1][name] for stack in manifest if stack[-1][0] in apk.USES_PERMISSIONS}
    assert permissions == {"android.permission.VIBRATE"}
    categories = {(stack[-1][1][name], stack[-3][1][name]) for stack in manifest if stack[-1][0] == "category"}
    assert ("android.intent.category.DEFAULT", "com.original.game.Launcher") in categories
    assert {entry for entry in categories if entry[0] == "android.intent.category.LAUNCHER"} == {
        ("android.intent.category.LAUNCHER", "android.app.NativeActivity")
    }
    meta = next(stack for stack in manifest if stack[-1][0] == "meta-data")
    assert meta[-2][1][name] == "android.app.NativeActivity"
    assert {name: "android.app.lib_name", value: "starfall_bootstrap"}.items() <= meta[-1][1].items()
    assert meta[-2][2][(apk.ANDROID, "exported")] == (apk.TYPE_BOOLEAN, apk.NO_INDEX)
    assert meta[-2][2][(apk.ANDROID, "screenOrientation")] == (apk.TYPE_INTEGER, 0)
    attrs = root.pool.indexes["value"]
    assert root.resources[attrs] == 0x01010024

    output = tmp_path / "rewritten.apk"
    apk.rebuild_apk(original, output, replacements={apk.MANIFEST: candidate})
    with zipfile.ZipFile(output) as archive:
        assert archive.testzip() is None
        assert archive.read(apk.MANIFEST) == candidate
    badging = run(aapt, "dump", "badging", output)
    assert f"package: name='{PROBE_PACKAGE}'" in badging
    assert "launchable-activity: name='android.app.NativeActivity'" in badging


@pytest.mark.parametrize("package_name", (PROBE_PACKAGE, PROBE_PACKAGE + ".fixture"))
def test_bootstrap_uri_uses_a_separate_view_filter(original_archive, tmp_path, monkeypatch, package_name):
    monkeypatch.syspath_prepend(str(ROOT / "tools"))
    import package_apk as apk
    from native_manifest import rewrite_native_manifest

    original, aapt = original_archive
    with zipfile.ZipFile(original) as archive:
        candidate = rewrite_native_manifest(archive.read(apk.MANIFEST), package_name, PROBE_LABEL)

    name = (apk.ANDROID, "name")
    scheme = (apk.ANDROID, "scheme")
    host = (apk.ANDROID, "host")
    filters = []
    for stack in elements(apk, candidate):
        if len(stack) < 4 or stack[2][1].get(name) != "android.app.NativeActivity":
            continue
        if stack[-1][0] == "intent-filter":
            filters.append([])
        elif len(stack) == 5 and stack[-2][0] == "intent-filter":
            filters[-1].append(stack[-1][:2])
    assert len(filters) == 2
    assert [("action", {name: "android.intent.action.MAIN"}),
            ("category", {name: "android.intent.category.LAUNCHER"})] in filters
    assert [("action", {name: "android.intent.action.VIEW"}),
            ("category", {name: "android.intent.category.DEFAULT"}),
            ("category", {name: "android.intent.category.BROWSABLE"}),
            ("data", {scheme: package_name, host: "bootstrap"})] in filters

    output = tmp_path / "routing.apk"
    apk.rebuild_apk(original, output, replacements={apk.MANIFEST: candidate})
    tree = run(aapt, "dump", "xmltree", "--file", apk.MANIFEST, output)
    assert f'scheme(0x01010027)="{package_name}"' in tree
    assert 'host(0x01010028)="bootstrap"' in tree


def test_original_application_and_components_are_retained(monkeypatch):
    if not ORIGINAL_APK.is_file():
        pytest.skip("Pinned original APK required")
    monkeypatch.syspath_prepend(str(ROOT / "tools"))
    import package_apk as apk
    from native_manifest import rewrite_native_manifest

    with zipfile.ZipFile(ORIGINAL_APK) as archive:
        source = archive.read(apk.MANIFEST)
    candidate = rewrite_native_manifest(source, PROBE_PACKAGE, PROBE_LABEL)
    original_package = apk.BinaryManifest(source).package_name()

    def component_properties(data):
        return {(stack[-1][0], stack[-1][1][apk.ANDROID, "name"]): stack[-1][1]
                for stack in elements(apk, data) if stack[-1][0] in apk.COMPONENTS
                and (apk.ANDROID, "name") in stack[-1][1]}

    before = component_properties(source)
    after = component_properties(candidate)
    assert after.keys() - before.keys() == {("activity", "android.app.NativeActivity")}
    assert before.keys() <= after.keys()
    assert before["application", "com.ano.gshell.AnoApplication"][apk.ANDROID, "appComponentFactory"] == (
        after["application", "com.ano.gshell.AnoApplication"][apk.ANDROID, "appComponentFactory"]
    )
    for component in before:
        original = before[component]
        actual = after[component]
        assert original.keys() == actual.keys()
        for attr, value in original.items():
            if component[0] == "application" and attr == (apk.ANDROID, "label"):
                assert actual[attr] == PROBE_LABEL
            elif attr in {(apk.ANDROID, "authorities"), (apk.ANDROID, "permission"),
                          (apk.ANDROID, "taskAffinity"), (apk.ANDROID, "readPermission"),
                          (apk.ANDROID, "writePermission")} and value:
                assert actual[attr] == ";".join(apk.package_prefix(part, original_package, PROBE_PACKAGE)
                                                for part in value.split(";"))
            else:
                assert actual[attr] == value


@pytest.mark.parametrize(("abi", "elf_class", "machine"), (
    ("arm64-v8a", 2, 183),
    ("armeabi-v7a", 1, 40),
))
def test_bootstrap_build_exports_process_resident_abi(tmp_path, abi, elf_class, machine):
    try:
        java_command("javac")
    except ValueError as error:
        pytest.skip(str(error))
    commands = ("clang", "ld.lld", "llvm-readelf")
    if missing := [name for name in commands if not shutil.which(name)]:
        pytest.skip("These build tools are required: " + ", ".join(missing))
    library = tmp_path / "android/native/libstarfall_bootstrap.so"
    run(sys.executable, "-B", ROOT / "tools/build_native.py", "--abi", abi, "--output", library)
    elf = library.read_bytes()
    assert elf[:6] == b"\x7fELF" + bytes((elf_class, 1))
    assert struct.unpack_from("<HH", elf, 16) == (3, machine)  # ET_DYN, target architecture
    dynamic = run("llvm-readelf", "--program-headers", "--dyn-symbols", "--dynamic", library)
    assert re.search(r"FUNC\s+GLOBAL\s+DEFAULT\s+\d+\s+ANativeActivity_onCreate\b", dynamic)
    assert "(NEEDED)" not in dynamic
    assert "NODELETE" in dynamic
    assert "libstarfall_bootstrap.so" in dynamic
    load_alignments = [int(line.split()[-1], 16) for line in dynamic.splitlines()
                       if line.strip().startswith("LOAD ")]
    assert load_alignments and min(load_alignments) >= 16384
