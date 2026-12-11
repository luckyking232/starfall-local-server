"""Fixed UnityCN script slot and block encoder from original_lua_bundle.py."""

from __future__ import annotations

import hashlib
from pathlib import Path

import lz4.block

if __package__:
    from .resource_reader import _find_text_asset, _script_hashes, load_environment, script_from_value
else:
    from resource_reader import _find_text_asset, _script_hashes, load_environment, script_from_value


ORIGINAL_BUNDLE_MD5 = "a3823a6ad7a5012068c80df2e86ebe11"


ORIGINAL_BUNDLE_SIZE = 7897630


BLOCK_INDEX = 122


BLOCK_START = 6041027


BLOCK_END = 6081833


UNCOMPRESSED_BLOCK_SIZE = 131072


SCRIPT_OFFSET = 29812


SCRIPT_LENGTH = 193


def get_bundle_decryptor(raw: bytes):
    return load_environment(raw).file.decryptor


def read_plain_block(raw: bytes) -> bytes:
    compressed = get_bundle_decryptor(raw).decrypt_block(
        raw[BLOCK_START:BLOCK_END], BLOCK_INDEX
    )
    if len(compressed) != BLOCK_END - BLOCK_START:
        raise ValueError("原块解密后的压缩尺寸不符")
    plain = lz4.block.decompress(bytes(compressed), uncompressed_size=UNCOMPRESSED_BLOCK_SIZE)
    if len(plain) != UNCOMPRESSED_BLOCK_SIZE:
        raise ValueError("原块解压尺寸不符")
    return plain


def _crypt_byte(decryptor, plain: int, index: int) -> int:
    bias = (
        decryptor.substitute[((index >> 2) & 3) + 4]
        + decryptor.substitute[index & 3]
        + decryptor.substitute[((index >> 4) & 3) + 8]
        + decryptor.substitute[((index % 256 >> 6) & 3) + 12]
    )
    inverse = [0] * 16
    for encoded, decoded in enumerate(decryptor.index):
        inverse[decoded] = encoded
    low = inverse[(plain & 0xF) + bias & 0xF]
    high = inverse[(plain >> 4) + bias & 0xF]
    return (high << 4) | low


def encrypt_block(decryptor, data: bytes, index: int) -> bytes:
    result = bytearray(data)
    offset = 0
    size = len(data)
    while offset < size:
        next_group = index + 1
        control = data[offset]
        result[offset] = _crypt_byte(decryptor, control, index)
        offset += 1
        index += 1
        literal_length = control >> 4
        match_length = control & 0xF
        if literal_length == 0xF:
            while True:
                if offset >= size:
                    raise ValueError("LZ4 字面量扩展长度不完整")
                value = data[offset]
                result[offset] = _crypt_byte(decryptor, value, index)
                offset += 1
                index += 1
                literal_length += value
                if value != 0xFF:
                    break
        offset += literal_length
        if offset > size:
            raise ValueError("LZ4 字面量长度越界")
        if offset < size:
            for _ in range(2):
                result[offset] = _crypt_byte(decryptor, data[offset], index)
                offset += 1
                index += 1
            if match_length == 0xF:
                while True:
                    if offset >= size:
                        raise ValueError("LZ4 匹配扩展长度不完整")
                    value = data[offset]
                    result[offset] = _crypt_byte(decryptor, value, index)
                    offset += 1
                    index += 1
                    if value != 0xFF:
                        break
        index = next_group
    return bytes(result)


def build_login_stub() -> bytes:
    source = b'dofile(Application.persistentDataPath.."/o")'
    if len(source) > SCRIPT_LENGTH:
        raise ValueError(f"登录加载器超过 {SCRIPT_LENGTH} 字节")
    return source + b" " * (SCRIPT_LENGTH - len(source))


def patch_login_bundle(original: bytes, stub: bytes, *, output: Path, compressor) -> dict:
    if len(original) != ORIGINAL_BUNDLE_SIZE or hashlib.md5(original).hexdigest() != ORIGINAL_BUNDLE_MD5:
        raise ValueError("输入不是已锁定的原始 Lua bundle")
    if len(stub) != SCRIPT_LENGTH or stub.startswith(b"\x1bLua"):
        raise ValueError("登录加载器必须是 193 字节的明文 Lua")
    decryptor = get_bundle_decryptor(original)
    plain = bytearray(read_plain_block(original))
    if not plain[SCRIPT_OFFSET:SCRIPT_OFFSET + 5] == b"\x1bLua\x00":
        raise ValueError("LoginScriptList 原始位置或字节码版本不符")
    plain[SCRIPT_OFFSET:SCRIPT_OFFSET + SCRIPT_LENGTH] = stub
    compressed = compressor(bytes(plain), BLOCK_END - BLOCK_START)
    if len(compressed) != BLOCK_END - BLOCK_START:
        raise ValueError("修改后的压缩尺寸未能保持原值")
    ciphertext = encrypt_block(decryptor, compressed, BLOCK_INDEX)
    patched = original[:BLOCK_START] + ciphertext + original[BLOCK_END:]
    if len(patched) != len(original):
        raise AssertionError("bundle 总尺寸变化")

    original_environment = load_environment(original)
    check_environment = load_environment(patched)
    original_hashes = _script_hashes(original_environment, excluded={"LoginScriptList.lua"})
    if _script_hashes(check_environment, excluded={"LoginScriptList.lua"}) != original_hashes:
        raise ValueError("单块修改影响了其他 Lua 资产")
    if script_from_value(_find_text_asset(check_environment, "LoginScriptList.lua")[1].m_Script) != stub:
        raise ValueError("LoginScriptList 回读内容不符")
    if check_environment.file.dataflags != original_environment.file.dataflags:
        raise ValueError("UnityFS dataflags 发生变化")

    output = Path(output)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(patched)
    return {
        "original_md5": ORIGINAL_BUNDLE_MD5,
        "patched_md5": hashlib.md5(patched).hexdigest(),
        "original_bytes": len(original),
        "patched_bytes": len(patched),
        "block_index": BLOCK_INDEX,
        "compressed_size": len(compressed),
        "unchanged_assets": len(original_hashes),
        "dataflags": check_environment.file.dataflags,
        "script": "LoginScriptList.lua",
        "script_bytes": len(stub),
    }
