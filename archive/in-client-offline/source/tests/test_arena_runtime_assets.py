import hashlib
import json
from pathlib import Path

import pytest


ROOT = Path(__file__).resolve().parents[1]
SNAPSHOT = ROOT / "resources/134405862109014364"


def test_arena_export_preserves_official_textasset_bytes(tmp_path):
    from tools.arena_runtime_assets import export_native_assets

    output, manifest = export_native_assets(SNAPSHOT, tmp_path)
    assert output.name == SNAPSHOT.name
    assert manifest == json.loads((output / "provenance.json").read_bytes())
    assert manifest["snapshot"] == int(SNAPSHOT.name)
    modules = {row["name"]: row for row in manifest["modules"]}
    assert len(modules) >= 67
    assert modules["BaseArenaLevel.lua"]["nativeBytes"] == 408
    assert modules["BattleMgr.lua"]["nativeBytes"] == 5664
    assert modules["Proto.lua"]["nativeBytes"] == 435569
    assert modules["BaseArenaLevel.lua"]["nativeSha256"] == "1476c16eec60d67fb20a6c7bf76ce9f93df0eb504ce4d5770f7049a18251d0bb"
    assert modules["BattleMgr.lua"]["nativeSha256"] == "c89cabfeb64260b256fb4d0651fc3741d3cb222d5e8af183017c5a11b5ccef6a"
    assert modules["Proto.lua"]["nativeSha256"] == "299cc0f19fa5a217b3bd1a111dc3f0a104fa3c3fbdc4727cd1db3a421b10d2f9"
    assert {"BaseCardHandBookGrow.lua", "BaseBadgeSuit.lua", "BaseSeal.lua", "BaseMonsterPart2999.lua"} <= modules.keys()
    assert len(list(output.glob("*.lua"))) == len(modules)
    expected_sources = json.loads((SNAPSHOT / "snapshot.json").read_bytes())["bundles"]
    bundle_by_name = {item["name"]: item for item in expected_sources}
    for name, row in modules.items():
        raw = (output / name).read_bytes()
        assert raw.startswith(b"\x1bLua\x00")
        assert len(raw) == row["nativeBytes"]
        assert hashlib.sha256(raw).hexdigest() == row["nativeSha256"]
        expected = bundle_by_name[row["bundle"]]
        assert (row["bundleMd5"], row["bundleBytes"]) == (expected["hash"], expected["size"])
    assert export_native_assets(SNAPSHOT, tmp_path) == (output, manifest)


def test_arena_export_refuses_different_target_and_unfrozen_bundle(tmp_path):
    from tools.arena_runtime_assets import export_native_assets

    output = tmp_path / "staged" / SNAPSHOT.name
    output.mkdir(parents=True)
    conflict = output / "BattleMgr.lua"
    conflict.write_bytes(b"present and different")
    with pytest.raises(ValueError, match="different arena asset"):
        export_native_assets(SNAPSHOT, output.parent)
    assert list(output.iterdir()) == [conflict]
    assert conflict.read_bytes() == b"present and different"
    with pytest.raises(ValueError, match="inside the frozen snapshot"):
        export_native_assets(SNAPSHOT, SNAPSHOT / "embedded")

    snapshot = tmp_path / "invalid" / SNAPSHOT.name
    (snapshot / "bundles").mkdir(parents=True)
    descriptor = json.loads((SNAPSHOT / "snapshot.json").read_bytes())
    (snapshot / "snapshot.json").write_text(json.dumps(descriptor), encoding="utf-8")
    for row in descriptor["bundles"]:
        if row["name"] in {"assets_lualogic.bundle", "assets_luaconfig.bundle"}:
            (snapshot / "bundles" / f'{row["hash"]}.bundle').write_bytes(b"wrong bytes")
    with pytest.raises(ValueError, match="frozen bundle bytes"):
        export_native_assets(snapshot, tmp_path / "unverified")
    assert not (tmp_path / "unverified").exists()


@pytest.mark.parametrize(("replace", "error"), [("../ActorData", "invalid or repeated"), ("ActorMgr", "invalid or repeated")])
def test_arena_module_index_rejects_unsafe_and_duplicate_names(tmp_path, monkeypatch, replace, error):
    from tools import arena_runtime_assets as assets

    index = tmp_path / "index.lua"
    index.write_text(assets.MODULE_INDEX.read_text(encoding="utf-8").replace("\nActorData\n", f"\n{replace}\n"),
                     encoding="utf-8")
    monkeypatch.setattr(assets, "MODULE_INDEX", index)
    with pytest.raises(ValueError, match=error):
        assets.read_module_index()
