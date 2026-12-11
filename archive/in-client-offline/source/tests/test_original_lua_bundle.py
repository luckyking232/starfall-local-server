import subprocess
from pathlib import Path

from tests.host_tools import lua_path

import pytest

from tools.lua_bundle import _script_hashes, load_environment
from tools.original_lua_bundle import (
    BLOCK_END,
    BLOCK_INDEX,
    BLOCK_START,
    SCRIPT_LENGTH,
    SCRIPT_OFFSET,
    build_login_stub,
    encrypt_block,
    get_bundle_decryptor,
    patch_login_bundle,
    read_plain_block,
)

ORIGINAL = Path("resources/134405862109014364/bundles/a3823a6ad7a5012068c80df2e86ebe11.bundle")


def original_bytes() -> bytes:
    if not ORIGINAL.is_file():
        pytest.skip("原始 Lua bundle 不在当前测试环境")
    return ORIGINAL.read_bytes()


def test_encrypt_block_reproduces_original_ciphertext():
    raw = original_bytes()
    decryptor = get_bundle_decryptor(raw)
    ciphertext = raw[BLOCK_START:BLOCK_END]
    compressed = decryptor.decrypt_block(ciphertext, BLOCK_INDEX)
    assert len(compressed) == BLOCK_END - BLOCK_START
    assert encrypt_block(decryptor, compressed, BLOCK_INDEX) == ciphertext


def test_original_block_contains_expected_lua_bytecode():
    plain = read_plain_block(original_bytes())
    assert len(plain) == 131072
    assert plain[SCRIPT_OFFSET:SCRIPT_OFFSET + SCRIPT_LENGTH].startswith(b"\x1bLua\x00")


def test_login_stub_is_193_byte_plain_lua(tmp_path):
    stub = build_login_stub()
    assert len(stub) == SCRIPT_LENGTH
    assert stub.endswith(b" ")
    assert b'dofile(Application.persistentDataPath.."/o")' in stub
    assert not stub.startswith(b"\x1bLua")
    luac = lua_path("LUAC54")
    if not luac.is_file():
        pytest.skip("Lua 5.4 语法检查器不可用")
    source = tmp_path / "login-stub.lua"
    source.write_bytes(stub)
    subprocess.run([str(luac), "-p", str(source)], check=True)


def test_login_stub_executes_external_file_and_original_login_modules(tmp_path):
    stub = build_login_stub()
    source = tmp_path / "login-stub.lua"
    source.write_bytes(stub)
    lua = lua_path("LUA54")
    if not lua.is_file():
        pytest.skip("Lua 5.4 运行时不可用")
    result = subprocess.run(
        [str(lua), "tests/lua/login_stub_test.lua", str(Path.cwd()), str(source)],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    assert "LOGIN_STUB_LUA_OK" in result.stdout


def test_patch_preserves_size_format_and_all_other_assets(tmp_path):
    from tools.lz4opt import fit_to_size

    raw = original_bytes()
    stub = build_login_stub()
    output = tmp_path / "patched.bundle"
    report = patch_login_bundle(raw, stub, output=output, compressor=fit_to_size)

    assert output.stat().st_size == len(raw)
    assert output.read_bytes()[:BLOCK_START] == raw[:BLOCK_START]
    assert output.read_bytes()[BLOCK_END:] == raw[BLOCK_END:]
    assert output.read_bytes()[BLOCK_START:BLOCK_END] != raw[BLOCK_START:BLOCK_END]
    assert report["compressed_size"] == BLOCK_END - BLOCK_START
    assert report["unchanged_assets"] == 13718

    original_environment = load_environment(raw)
    patched_environment = load_environment(output.read_bytes())
    assert patched_environment.file.dataflags == original_environment.file.dataflags == 0x643
    original_scripts = _script_hashes(original_environment, excluded={"LoginScriptList.lua"})
    patched_scripts = _script_hashes(patched_environment, excluded={"LoginScriptList.lua"})
    assert patched_scripts == original_scripts
    login = next(
        obj.read() for obj in patched_environment.objects
        if getattr(getattr(obj, "type", None), "name", "") == "TextAsset"
        and obj.read().m_Name == "LoginScriptList.lua"
    )
    from tools.lua_bundle import script_from_value
    assert script_from_value(login.m_Script) == stub
