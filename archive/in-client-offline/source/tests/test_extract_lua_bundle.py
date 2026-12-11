from types import SimpleNamespace

import pytest

from tools.extract_lua_bundle import extract_text_assets
from tools.lua_bundle import script_to_value


class Reader:
    def __init__(self, name, payload):
        self.type = SimpleNamespace(name="TextAsset")
        self.asset = SimpleNamespace(m_Name=name, m_Script=script_to_value(payload))

    def read(self):
        return self.asset


def test_extract_text_assets_writes_original_bytecode(tmp_path):
    environment = SimpleNamespace(objects=[
        Reader("First.lua", b"\x1bLua-first"),
        Reader("Second.lua", b"\x1bLua-second"),
        SimpleNamespace(type=SimpleNamespace(name="AssetBundle")),
    ])

    report = extract_text_assets(environment, tmp_path)

    assert report["written"] == 2
    assert report["skipped"] == 0
    assert (tmp_path / "First.lua").read_bytes() == b"\x1bLua-first"
    assert (tmp_path / "Second.lua").read_bytes() == b"\x1bLua-second"


def test_extract_text_assets_skips_identical_and_rejects_duplicates(tmp_path):
    (tmp_path / "First.lua").write_bytes(b"same")
    environment = SimpleNamespace(objects=[
        Reader("First.lua", b"same"),
        Reader("First.lua", b"different"),
    ])

    with pytest.raises(ValueError, match="重复"):
        extract_text_assets(environment, tmp_path)

    assert (tmp_path / "First.lua").read_bytes() == b"same"


def test_extract_text_assets_rejects_unsafe_name(tmp_path):
    environment = SimpleNamespace(objects=[Reader("../escape.lua", b"data")])
    with pytest.raises(ValueError, match="名称"):
        extract_text_assets(environment, tmp_path)
    assert not (tmp_path.parent / "escape.lua").exists()


def test_extract_normalizes_zero_version_and_overwrites_derived_copy(tmp_path):
    (tmp_path / "First.lua").write_bytes(b"old-derived")
    environment = SimpleNamespace(objects=[Reader("First.lua", b"\x1bLua\x00rest")])

    report = extract_text_assets(environment, tmp_path, overwrite=True)

    assert (tmp_path / "First.lua").read_bytes() == b"\x1bLuaT\x00rest"
    assert report["normalized"] == 1
