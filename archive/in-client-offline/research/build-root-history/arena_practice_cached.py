from hashlib import sha256
from pathlib import Path

import pytest

from tests import test_offline_arena_lua, test_offline_historical_market_lua


ROOT = Path(__file__).resolve().parent


@pytest.fixture(scope="session")
def original_host_bytecode():
    focused = ROOT / "pytest-arena-chain-focused/original-arena0/host"
    standard = ROOT / "pytest-arena-chain-full/original-arena0/host"
    files = sorted(focused.glob("*.lua"))
    assert len(files) == 91
    for file in files:
        assert sha256(file.read_bytes()).digest() == sha256((standard / file.name).read_bytes()).digest()
    return focused


@pytest.fixture(scope="module")
def original_market_bytecode():
    cached = ROOT / "pytest-arena-chain-full/market-original-lua0"
    assert len(list(cached.glob("*.lua"))) == 9
    return cached


def pytest_configure():
    test_offline_arena_lua.original_host_bytecode = original_host_bytecode
    test_offline_historical_market_lua.original_market_bytecode = original_market_bytecode
