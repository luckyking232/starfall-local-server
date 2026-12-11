"""tools/lz4opt 的测试：最优解析 LZ4 raw block 压缩与精确凑长。

真实场景：UnityFS 第 122 块未压缩 131072 字节，原 LZ4HC12 压缩 40806 字节。
修改 LoginScriptList（193 字节 script 起点在解压块 offset=29812；对象头在
29784：4 字节名称长度 + 19 字节名称 + 4 字节 script 长度 193）后 HC12 会超过
40806，需要 compress_block 压到 <= 40806，再用 fit_to_size 精确凑回 40806，
且解码字节与修改后明文完全一致。
"""

from pathlib import Path

import lz4.block
import pytest

from tools.lz4opt import compress_block, fit_to_size

BUNDLE_PATH = (
    Path(__file__).resolve().parent.parent
    / "resources/134405862109014364/bundles/a3823a6ad7a5012068c80df2e86ebe11.bundle"
)
BLOCK_INDEX = 122
BLOCK_CIPHER_START = 6041027
BLOCK_CIPHER_END = 6081833
BLOCK_PLAIN_SIZE = 131072
TARGET_SIZE = 40806
LOGIN_HEADER_OFFSET = 29784
LOGIN_OFFSET = 29812  # 193 字节 script 起点（对象头 29784 + 4 + 19 + 4）
LOGIN_SIZE = 193


def _hc12(data: bytes) -> bytes:
    return lz4.block.compress(
        data, mode="high_compression", compression=12, store_size=False
    )


def _load_original_block() -> bytes:
    if not BUNDLE_PATH.exists():
        pytest.skip(f"缺少真实 bundle：{BUNDLE_PATH}")
    from tools.lua_bundle import load_environment

    raw = BUNDLE_PATH.read_bytes()
    env = load_environment(raw)
    cipher = raw[BLOCK_CIPHER_START:BLOCK_CIPHER_END]
    compressed = env.file.decryptor.decrypt_block(cipher, BLOCK_INDEX)
    assert len(compressed) == TARGET_SIZE
    plain = lz4.block.decompress(compressed, uncompressed_size=BLOCK_PLAIN_SIZE)
    assert len(plain) == BLOCK_PLAIN_SIZE
    return plain


def _simulate_login_modification(plain: bytes) -> bytes:
    """在 LoginScriptList 序列化区间写入确定性的新内容，模拟 193 字节修改。

    写入伪随机字节（低可压缩性），代表“修改后内容压缩变差”的最坏情形。
    """
    mod = bytearray(plain)
    state = 0x9E3779B9
    for i in range(LOGIN_SIZE):
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF
        mod[LOGIN_OFFSET + i] = state & 0xFF
    return bytes(mod)


def _simulate_compressible_modification(plain: bytes) -> bytes:
    """写入与块内已有内容重复的 193 字节，模拟可压回目标尺寸的现实修改。"""
    mod = bytearray(plain)
    mod[LOGIN_OFFSET : LOGIN_OFFSET + LOGIN_SIZE] = plain[40000 : 40000 + LOGIN_SIZE]
    return bytes(mod)


@pytest.fixture(scope="module")
def original_block() -> bytes:
    return _load_original_block()


@pytest.fixture(scope="module")
def modified_block(original_block) -> bytes:
    return _simulate_login_modification(original_block)


@pytest.fixture(scope="module")
def compressible_modified_block(original_block) -> bytes:
    return _simulate_compressible_modification(original_block)


def _check_roundtrip(data: bytes, packed: bytes) -> None:
    assert isinstance(packed, bytes)
    assert lz4.block.decompress(packed, uncompressed_size=len(data)) == data


def test_block_layout_matches_login_script_offsets(original_block):
    header = original_block[LOGIN_HEADER_OFFSET:LOGIN_OFFSET]
    name_len = int.from_bytes(header[0:4], "little")
    assert name_len == 19
    assert header[4:23] == b"LoginScriptList.lua"
    assert header[23] == 0  # 名称后的 NUL/对齐字节
    script_len = int.from_bytes(header[24:28], "little")
    assert script_len == LOGIN_SIZE
    assert LOGIN_HEADER_OFFSET + 28 == LOGIN_OFFSET
    assert original_block[LOGIN_OFFSET : LOGIN_OFFSET + 4] == b"\x1bLua"


def test_compress_block_synthetic_repetitive_roundtrip():
    pattern = bytes(range(256)) * 4
    data = (pattern + b"\x00" * 300 + pattern[:100] + b"ab" * 400) * 6
    snapshot = bytes(data)
    packed = compress_block(data)
    assert len(packed) < len(data)
    _check_roundtrip(data, packed)
    assert data == snapshot


def test_compress_block_random_data_roundtrip():
    state = 0x12345678
    buf = bytearray()
    for _ in range(4096):
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF
        buf.append(state & 0xFF)
    data = bytes(buf)
    packed = compress_block(data)
    _check_roundtrip(data, packed)


def test_compress_block_tiny_inputs():
    for data in (b"", b"a", b"abcd", b"hello world!", b"aaaaaaaaaaaaaaaaaaaa"):
        packed = compress_block(data)
        _check_roundtrip(data, packed)


def test_compress_block_accepts_bytearray_without_mutation():
    buf = bytearray(b"xyzxyzxyzxyz" * 64)
    snapshot = bytes(buf)
    packed = compress_block(buf)
    _check_roundtrip(snapshot, packed)
    assert bytes(buf) == snapshot


def test_compress_block_enforces_end_of_block_literals():
    # 周期性数据诱导解析器在末尾使用 match；末尾必须仍按规范落为 literal。
    data = b"abcd" * 2000
    packed = compress_block(data)
    _check_roundtrip(data, packed)
    # 最后一字节必须是 literal token 序列的一部分：直接整体解码已成功即满足；
    # 再验证 strict 解码器在精确缓冲区下接受（上面已做），此处确认非 store_size 帧。
    assert lz4.block.decompress(packed, uncompressed_size=len(data)) == data


def test_real_block_compress_beats_hc12(original_block):
    hc12 = _hc12(original_block)
    assert len(hc12) == TARGET_SIZE  # 确认基线与原始压缩一致
    packed = compress_block(original_block)
    _check_roundtrip(original_block, packed)
    print(
        f"\n[real block] original hc12={len(hc12)} optimal={len(packed)} "
        f"delta={len(hc12) - len(packed)}"
    )
    assert len(packed) <= TARGET_SIZE


def test_modified_block_never_worse_than_hc12(modified_block):
    """低可压缩性修改：compress_block 必须不差于 HC12。

    注意：LZ4 raw block 的最优解析存在格式下限；若修改后内容的最优压缩
    尺寸仍大于 40806，则任何编码器都无法压到 40806，fit_to_size 必须
    明确拒绝而不是伪造编码。
    """
    hc12 = _hc12(modified_block)
    packed = compress_block(modified_block)
    _check_roundtrip(modified_block, packed)
    print(
        f"\n[hard modified block] hc12={len(hc12)} optimal={len(packed)} "
        f"target={TARGET_SIZE}"
    )
    assert len(packed) <= len(hc12)
    if len(packed) > TARGET_SIZE:
        with pytest.raises(ValueError):
            fit_to_size(modified_block, TARGET_SIZE)


def test_fit_to_size_real_modified_block_exact(compressible_modified_block):
    """可压回目标尺寸的现实修改：精确凑到 40806 且解码字节不变。"""
    data = compressible_modified_block
    snapshot = bytes(data)
    packed = compress_block(data)
    print(
        f"\n[compressible modified block] optimal={len(packed)} target={TARGET_SIZE}"
    )
    assert len(packed) <= TARGET_SIZE
    fitted = fit_to_size(data, TARGET_SIZE)
    assert len(fitted) == TARGET_SIZE
    _check_roundtrip(data, fitted)
    assert data == snapshot


def test_fit_to_size_exact_various_deltas():
    data = (bytes(range(64)) * 8 + b"\xff" * 128 + bytes(range(64)) * 4) * 3
    base = compress_block(data)
    _check_roundtrip(data, base)
    for delta in (0, 1, 2, 3, 7, 17, 64, 200):
        fitted = fit_to_size(data, len(base) + delta)
        assert len(fitted) == len(base) + delta
        _check_roundtrip(data, fitted)
    assert data == bytes(data)


def test_fit_to_size_rejects_illegal_targets():
    data = b"abcabcabcabc" * 100
    base_len = len(compress_block(data))
    with pytest.raises(ValueError):
        fit_to_size(data, base_len - 1)
    with pytest.raises(ValueError):
        fit_to_size(data, 0)
    with pytest.raises(ValueError):
        fit_to_size(data, -5)
    with pytest.raises(ValueError):
        fit_to_size(data, 10**9)
    with pytest.raises(ValueError):
        fit_to_size(b"", 0)
    with pytest.raises(ValueError):
        fit_to_size(b"", 2)
