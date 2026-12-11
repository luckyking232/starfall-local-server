import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import zipfile

import pytest

from tools.build_host import require_android_sdk, sdk_executable
from tools.toolchain import java_command


ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "dev/fallstar/standalone"
SOURCE = ROOT / "host/src" / PACKAGE
JAVA_TEST = ROOT / "host/tests/jvm" / PACKAGE / "ResourcePreparerTest.java"
BRIDGE_TEST = JAVA_TEST.with_name("BridgeFileWorkerTest.java")
READY_TEST = JAVA_TEST.with_name("BridgeReadinessTest.java")


def run(*args):
    if args[0] in {"java", "javac"}:
        args = (java_command(args[0]), *args[1:])
    result = subprocess.run(
        args, cwd=ROOT, capture_output=True, encoding="utf-8", errors="replace", check=False,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


@pytest.fixture(scope="module")
def resource_classes(tmp_path_factory):
    sources = [SOURCE / f"{name}.java" for name in (
        "ResourcePreparer", "AtomicFiles", "BridgeFileWorker", "BridgeReadiness", "ProcessIdentity",
    )]
    assert all(source.is_file() for source in sources), "The host resource preparer has not been implemented."
    classes = tmp_path_factory.mktemp("resource-classes")
    run("javac", "--release", "8", "-encoding", "UTF-8", "-d", str(classes), *map(str, sources), str(JAVA_TEST))
    return classes


@pytest.mark.parametrize("case", (
    "resume", "repair", "version", "paths", "space", "length", "invalid-target", "invalid-release", "broken-manifest",
))
def test_resource_preparation(case, tmp_path, resource_classes):
    source = tmp_path / "input.apk"
    with zipfile.ZipFile(source, "w", compression=zipfile.ZIP_DEFLATED) as asset_zip:
        asset_zip.writestr("assets/offline/first", b"first")
        asset_zip.writestr("assets/offline/second", b"second")
        asset_zip.writestr("assets/offline/new", b"second-v2")
        asset_zip.writestr("assets/offline/wrong", b"incorrect")
        asset_zip.writestr("assets/offline/manifest.json", b'{"schema":1}')
        manifest = asset_zip.getinfo("assets/offline/manifest.json")
    if case == "broken-manifest":
        with source.open("r+b") as archive:
            archive.seek(manifest.header_offset + 26)
            name_length, extra_length = struct.unpack("<HH", archive.read(4))
            archive.seek(name_length + extra_length, os.SEEK_CUR)
            archive.write(b"\x07")  # The first DEFLATE block uses invalid type 3.
    output = run("java", "-cp", str(resource_classes), "dev.fallstar.standalone.ResourcePreparerTest",
                 case, str(source), str(tmp_path / "persistent"))
    assert f"RESOURCE_OK {case}" in output


@pytest.fixture(scope="module")
def bridge_classes(tmp_path_factory):
    worker = SOURCE / "BridgeFileWorker.java"
    assert worker.is_file(), "The host file bridge has not been implemented."
    classes = tmp_path_factory.mktemp("bridge-classes")
    run("javac", "--release", "8", "-encoding", "UTF-8", "-d", str(classes),
        str(SOURCE / "AtomicFiles.java"), str(worker), str(BRIDGE_TEST))
    return classes


@pytest.mark.parametrize("case", ("completion", "failure", "duplicate", "startup"))
def test_bridge_file_transport(case, tmp_path, bridge_classes):
    outcome = run("java", "-cp", str(bridge_classes), "dev.fallstar.standalone.BridgeFileWorkerTest",
                  case, str(tmp_path))
    assert f"BRIDGE_OK {case}" in outcome


@pytest.fixture(scope="module")
def readiness_classes(tmp_path_factory):
    sources = [SOURCE / f"{name}.java" for name in ("AtomicFiles", "BridgeReadiness", "ProcessIdentity")]
    assert all(source.is_file() for source in sources), "The process readiness gate has not been implemented."
    classes = tmp_path_factory.mktemp("readiness-classes")
    run("javac", "--release", "8", "-encoding", "UTF-8", "-d", str(classes),
        *map(str, sources), str(READY_TEST))
    return classes


@pytest.mark.parametrize("case", ("process-stat", "order", "failure", "reentry"))
def test_host_readiness(case, tmp_path, readiness_classes):
    outcome = run("java", "-cp", str(readiness_classes), "dev.fallstar.standalone.BridgeReadinessTest",
                  case, str(tmp_path))
    assert f"READY_OK {case}" in outcome


def test_production_host_dex_and_isolated_bridge_test_apk(tmp_path):
    builder = ROOT / "tools/build_host.py"
    assert builder.is_file(), "The Android host and SQLite test APK build is missing."
    dex = tmp_path / "host.dex"
    apk = tmp_path / "host-test.apk"
    sdk = require_android_sdk()
    tools = sdk / "build-tools/35.0.0"
    build_log = run(sys.executable, str(builder), "--sdk", str(sdk),
                    "--output", str(dex), "--test-output", str(apk))
    assert "header mismatch" not in build_log.lower(), build_log

    disassembler = sdk_executable(tools, "dexdump")
    dump = run(str(disassembler), "-d", str(dex))
    classes = set(re.findall(r"Class descriptor\s*:\s*'([^']+)'", dump))
    assert classes
    assert all(klass.startswith(f"L{PACKAGE}/") for klass in classes)
    assert f"L{PACKAGE}/NativeBootstrap;" in classes
    assert f"L{PACKAGE}/NativeBridge;" in classes
    assert f"L{PACKAGE}/BridgeObserver;" in classes
    assert f"L{PACKAGE}/BridgeTestActivity;" not in classes
    assert f"L{PACKAGE}/BootActivity;" not in classes
    assert f"L{PACKAGE}/StandaloneApplication;" not in classes
    assert "Lcom/ano/gshell/AnoApplication;" not in dump
    start = re.search(r"name\s*:\s*'start'\s+type\s*:\s*'\(Landroid/app/Activity;\)V'\s+access\s*:\s*([^\n]+)", dump)
    assert start and all(flag in start[1] for flag in ("PUBLIC", "STATIC"))
    dispatch = re.search(
        r"name\s*:\s*'dispatch'\s+type\s*:\s*'\(Ljava/lang/String;\)V'\s+access\s*:\s*([^\n]+)", dump,
    )
    assert dispatch and all(flag in dispatch[1] for flag in ("PUBLIC", "STATIC", "SYNCHRONIZED"))

    aapt2 = sdk_executable(tools, "aapt2")
    assert "package: name='dev.fallstar.standalone.hosttest'" in run(str(aapt2), "dump", "badging", str(apk))
    with zipfile.ZipFile(apk) as archive:
        assert archive.testzip() is None
        assert "assets/offline/local-seed.json" in archive.namelist()
        executable = archive.read("classes.dex")
        assert b"Ldev/fallstar/standalone/BridgeTestActivity;" in executable
        assert b"Lcom/ano/gshell/AnoApplication;" not in executable
