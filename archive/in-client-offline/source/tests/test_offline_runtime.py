import hashlib
import os
import subprocess
from pathlib import Path

import pytest

import tools.offline_runtime as offline_runtime
from tools.offline_runtime import (
    ORIGINAL_IL2CPP_SHA256,
    build_native_library,
    encode_bl,
    validate_original_library,
)


def test_encode_bl_matches_verified_player_data_path_instruction():
    assert encode_bl(0x163469C, 0x1545F7C) == 0x97FC4638


def test_encode_bl_rejects_unaligned_and_out_of_range_targets():
    with pytest.raises(ValueError, match="aligned"):
        encode_bl(0x1000, 0x1002)
    with pytest.raises(ValueError, match="range"):
        encode_bl(0x1000, 0x8001000)
    with pytest.raises(ValueError, match="range"):
        encode_bl(0x8000004, 0)


def test_validate_original_library_pins_version_and_original_instructions(tmp_path):
    source = Path("build/control/decoded/lib/arm64-v8a/libil2cpp.so")
    if not source.is_file():
        pytest.skip("官方反解库不在当前测试环境")
    report = validate_original_library(source)
    assert report["sha256"] == ORIGINAL_IL2CPP_SHA256
    assert report["instructions"] == {
        "player_data_path": "472f95fe",
        "updatable": "7cc06950",
        "lua_cache_query": "b4d72194",
    }

    modified = tmp_path / "libil2cpp.so"
    payload = bytearray(source.read_bytes())
    payload[0x163469C] ^= 1
    modified.write_bytes(payload)
    with pytest.raises(ValueError, match="版本不匹配"):
        validate_original_library(modified)


def test_validate_original_library_identifies_changed_instruction(tmp_path, monkeypatch):
    source = Path("build/control/decoded/lib/arm64-v8a/libil2cpp.so")
    if not source.is_file():
        pytest.skip("官方反解库不在当前测试环境")
    payload = bytearray(source.read_bytes())
    payload[0x163469C] ^= 1
    modified = tmp_path / "libil2cpp.so"
    modified.write_bytes(payload)
    monkeypatch.setattr(offline_runtime, "ORIGINAL_IL2CPP_SHA256", hashlib.sha256(payload).hexdigest())
    with pytest.raises(ValueError, match="player_data_path"):
        validate_original_library(modified)


def test_native_library_is_freestanding_and_exports_jni_entry(tmp_path):
    llvm = Path(os.environ.get("STARFALL_LLVM_BIN", "tools/vendor/llvm-mingw/bin"))
    clang = llvm / "clang.exe"
    readobj = llvm / "llvm-readobj.exe"
    if not clang.is_file() or not readobj.is_file():
        pytest.skip("AArch64 freestanding 工具链不可用")
    output = build_native_library(Path("native/offline_runtime.c"), clang, tmp_path / "liboffline.so")
    assert output.is_file()
    metadata = subprocess.run(
        [str(readobj), "--file-headers", "--needed-libs", "--dyn-symbols", str(output)],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    assert "aarch64" in metadata.lower()
    assert "Java_starfall_OfflineComponentFactory_nativeInstall" in metadata
    assert "NEEDED" not in metadata
