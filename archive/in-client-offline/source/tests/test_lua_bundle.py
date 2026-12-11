from types import SimpleNamespace

from tools.lua_bundle import (
    add_text_asset,
    compile_lua,
    replace_text_asset,
    restore_prefix,
    script_from_value,
    script_to_value,
    split_prefix,
)


class FakeAsset:
    def __init__(self, reader, name, script=b""):
        self.object_reader = reader
        self.m_Name = name
        self.m_Script = script_to_value(script)
        self.saved = False

    def save(self):
        self.saved = True
        self.object_reader.saved_asset = self


class FakeReader:
    def __init__(self, assets_file, path_id, asset):
        self.assets_file = assets_file
        self.path_id = path_id
        self.asset = asset
        self.type = SimpleNamespace(name="TextAsset")

    def read(self):
        return getattr(self, "saved_asset", self.asset)


class FakeBundle:
    def __init__(self, container, preload_table):
        self.m_Container = container
        self.m_PreloadTable = preload_table
        self.saved = False

    def save(self):
        self.saved = True


def _environment():
    objects = {}
    assets_file = SimpleNamespace(objects=objects)
    reader = FakeReader(assets_file, 10, None)
    asset = FakeAsset(reader, "LoginScriptList.lua", b"original")
    reader.asset = asset
    objects[10] = reader
    pointer = SimpleNamespace(m_PathID=10)
    info = SimpleNamespace(asset=pointer, preloadIndex=0, preloadSize=1)
    bundle_reader = SimpleNamespace(
        type=SimpleNamespace(name="AssetBundle"),
        read=lambda: bundle,
    )
    bundle = FakeBundle([("assets/lua/loginscriptlist.lua.bytes", info)], [pointer])
    bundle_reader.read = lambda: bundle
    env = SimpleNamespace(objects=[reader, bundle_reader])
    return env, reader, asset, bundle


def test_prefix_split_and_restore_preserves_original_bytes():
    raw = b"x" * 32 + b"UnityFS" + b"payload"
    prefix, unity = split_prefix(raw)
    assert prefix == b"x" * 32
    assert unity == b"UnityFSpayload"
    assert restore_prefix(prefix, b"packed") == b"x" * 32 + b"packed"


def test_script_value_roundtrip_preserves_arbitrary_bytecode():
    payload = b"\x1bLua\x00\xff\x80\xe4\xb8\xad"
    assert script_from_value(script_to_value(payload)) == payload


def test_compile_lua_invokes_luac_and_reads_output(tmp_path, monkeypatch):
    calls = []

    def run(command, check):
        calls.append((command, check))
        output = tmp_path / "out.lua"
        output.write_bytes(b"\x1bLua-bytecode")
        return SimpleNamespace(returncode=0)

    monkeypatch.setattr("tools.lua_bundle.subprocess.run", run)
    result = compile_lua("return true\n", tmp_path / "luac54.exe", tmp_path, emit_source=False)
    assert result == b"\x1bLua-bytecode"
    assert calls[0][1] is True
    assert calls[0][0][0].endswith("luac54.exe")


def test_compile_lua_defaults_to_plaintext_source(tmp_path):
    source = "return { name = '离线' }\n"
    result = compile_lua(source, tmp_path / "unused-luac.exe", tmp_path)
    assert result == source.encode("utf-8")


def test_add_text_asset_clones_object_and_registers_container():
    env, reader, source, bundle = _environment()
    added = add_text_asset(
        env,
        source_name="LoginScriptList.lua",
        new_name="OfflineBootstrap.lua",
        container_path="assets/lua/offlinebootstrap.lua.bytes",
        payload=b"new-bytecode",
    )

    assert added.m_Name == "OfflineBootstrap.lua"
    assert added.object_reader.path_id == 11
    assert reader.assets_file.objects[11].read().m_Name == "OfflineBootstrap.lua"
    assert script_from_value(added.m_Script) == b"new-bytecode"
    assert script_from_value(source.m_Script) == b"original"
    assert bundle.m_Container[-1][0] == "assets/lua/offlinebootstrap.lua.bytes"
    assert bundle.m_Container[-1][1].asset.m_PathID == 11
    assert bundle.saved is True


def test_replace_text_asset_changes_only_requested_asset():
    env, _reader, source, _bundle = _environment()
    replaced = replace_text_asset(env, "LoginScriptList.lua", b"replacement")
    assert replaced is source
    assert script_from_value(source.m_Script) == b"replacement"
    assert source.saved is True


def test_add_module_set_adds_independent_assets():
    from tools.lua_bundle import add_module_set

    env, reader, _source, _bundle = _environment()
    added = add_module_set(env, {
        "OfflineBootstrap.lua": b"bootstrap",
        "OfflineProfile.lua": b"profile",
        "OfflineBattle.lua": b"battle",
    })

    assert added == ["OfflineBattle.lua", "OfflineBootstrap.lua", "OfflineProfile.lua"]
    assert len(reader.assets_file.objects) == 4
    assert reader.assets_file.objects[11].read().m_Name == "OfflineBattle.lua"
    assert reader.assets_file.objects[12].read().m_Name == "OfflineBootstrap.lua"
    assert reader.assets_file.objects[13].read().m_Name == "OfflineProfile.lua"
    assert len(_bundle.m_PreloadTable) == 4
    for _key, info in _bundle.m_Container:
        assert _bundle.m_PreloadTable[info.preloadIndex].m_PathID == info.asset.m_PathID


def test_real_bundle_registers_every_module_and_preload_entry(tmp_path):
    from pathlib import Path

    from tests.host_tools import lua_path
    from tools.lua_bundle import load_environment, patch_lualogic_bundle

    root = Path(__file__).resolve().parents[1]
    original = (root / "resources" / "134405862109014364" / "bundles" / "a3823a6ad7a5012068c80df2e86ebe11.bundle").read_bytes()
    original_environment = load_environment(original)
    original_bundle = next(obj for obj in original_environment.objects if obj.type.name == "AssetBundle").read()
    patched, _report = patch_lualogic_bundle(
        original,
        login_source='local require = require\nrequire("LoginMgr")\nrequire("LoginData")\nrequire("LoginService")\nrequire("OfflineBootstrap")\n',
        bootstrap_source="return {}\n",
        extra_modules={"OfflineProfile.lua": "return {}\n", "OfflineBattle.lua": "return {}\n"},
        luac_path=lua_path("LUAC54"),
        work_dir=tmp_path,
    )
    environment = load_environment(patched)
    bundle = next(obj for obj in environment.objects if obj.type.name == "AssetBundle").read()
    paths = {key for key, _info in bundle.m_Container}

    assert len(bundle.m_Container) == len(original_bundle.m_Container) + 3
    assert len(bundle.m_PreloadTable) == len(original_bundle.m_PreloadTable) + 3
    for name in ("offlinebootstrap", "offlineprofile", "offlinebattle"):
        path = f"assets/lua/{name}.lua.bytes"
        assert path in paths
        info = next(info for key, info in bundle.m_Container if key == path)
        assert 0 <= info.preloadIndex < len(bundle.m_PreloadTable)
        assert bundle.m_PreloadTable[info.preloadIndex].m_PathID == info.asset.m_PathID
