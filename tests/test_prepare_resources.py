import hashlib
import json
import zipfile

import pytest

from tools import build, resource_chunks


def json_file(path, value):
    path.write_text(json.dumps(value), encoding="utf-8")


@pytest.fixture
def tiny_resources(tmp_path):
    source = tmp_path / "miniature.apk"
    source.write_bytes(b"small fixed official input for the restore test")
    resources = tmp_path / "resources"
    base = resources / "base/official-build23"
    chunks = resource_chunks.split_file(source, base, chunk_size=16)
    stage = resources / "frozen"
    bundle = stage / "Bundles/test.bundle"
    bundle.parent.mkdir(parents=True)
    bundle.write_bytes(b"frozen contents")
    json_file(stage / "staging-manifest.json", {
        "version": 1, "snapshot_timestamp": int(build.RESOURCE_VERSION),
        "files": [{"path": "Bundles/test.bundle", "size": bundle.stat().st_size,
                   "md5": hashlib.md5(bundle.read_bytes(), usedforsecurity=False).hexdigest()}],
    })
    inventory = {
        "schema": 1, "resourceVersion": build.RESOURCE_VERSION, "stageRoot": "frozen",
        "officialApk": {"manifest": "base/official-build23/manifest.json",
                        "size": chunks["size"], "sha256": chunks["sha256"]},
        "files": [{"path": path.relative_to(resources).as_posix(), "size": path.stat().st_size,
                   "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
                  for path in sorted(resources.rglob("*")) if path.is_file()],
    }
    json_file(resources / "inventory.json", inventory)
    return resources, inventory, source, bundle


def test_preparation_restores_small_verified_input_and_repairs_bad_cache(tiny_resources, tmp_path):
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, source, _ = tiny_resources
    cache = tmp_path / "with spaces" / "inputs"
    identity = inventory["officialApk"]
    result = _prepare_inputs(resources, cache, expected_apk=(identity["size"], identity["sha256"]))
    assert result.parent == cache
    assert result.read_bytes() == source.read_bytes()
    result.write_bytes(b"damaged cache")
    assert _prepare_inputs(resources, cache, expected_apk=(identity["size"], identity["sha256"])) == result
    assert result.read_bytes() == source.read_bytes()


@pytest.mark.parametrize("damage", ["changed bundle", "unlisted bundle", "missing inventory row", "foreign version"])
def test_preparation_rejects_damaged_inventory(tiny_resources, tmp_path, damage):
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, _, bundle = tiny_resources
    identity = inventory["officialApk"]
    if damage == "changed bundle":
        bundle.write_bytes(b"changed bundle!")
    elif damage == "unlisted bundle":
        bundle.with_name("unlisted.bundle").write_bytes(b"unlisted")
    elif damage == "missing inventory row":
        inventory["files"].remove(next(item for item in inventory["files"] if item["path"].endswith("test.bundle")))
    else:
        inventory["resourceVersion"] = "1234"
    json_file(resources / "inventory.json", inventory)
    cache = tmp_path / "inputs"
    with pytest.raises(ValueError, match="inventory|frozen resource version"):
        _prepare_inputs(resources, cache, expected_apk=(identity["size"], identity["sha256"]))
    assert not cache.exists()


def test_production_preparation_rejects_foreign_apk_identity(tiny_resources, tmp_path):
    from tools.prepare_resources import _prepare_inputs

    resources, _, _, _ = tiny_resources
    with pytest.raises(ValueError, match="official APK identity"):
        _prepare_inputs(resources, tmp_path / "inputs")


def test_preparation_rejects_a_reissued_inventory_under_the_same_version(tiny_resources, tmp_path):
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, _, _ = tiny_resources
    identity = inventory["officialApk"]
    path = resources / "inventory.json"
    pinned_digest = hashlib.sha256(path.read_bytes()).hexdigest()
    path.write_bytes(path.read_bytes() + b"\n")
    with pytest.raises(ValueError, match="fixed resource inventory SHA-256"):
        _prepare_inputs(resources, tmp_path / "inputs", expected_apk=(identity["size"], identity["sha256"]),
                        expected_inventory_sha256=pinned_digest)


def test_preparation_checks_the_restored_identity_before_publication(tiny_resources, tmp_path, monkeypatch):
    from tools import prepare_resources
    from tools.project_inputs import APK_NAME

    resources, inventory, _, _ = tiny_resources
    identity = inventory["officialApk"]
    cache = tmp_path / "inputs"
    cache.mkdir()
    prior = cache / APK_NAME
    prior.write_bytes(b"an existing cache file")
    replacement = tmp_path / "replacement.apk"
    replacement.write_bytes(b"foreign data")
    foreign = tmp_path / "foreign"
    resource_chunks.split_file(replacement, foreign, chunk_size=16)
    restore_file = resource_chunks.restore_file

    # Model a different valid chunk set reaching the codec after inventory verification.
    def changed_manifest(_manifest, output):
        return restore_file(foreign / "manifest.json", output)

    monkeypatch.setattr(prepare_resources.resource_chunks, "restore_file", changed_manifest)
    with pytest.raises(ValueError, match="restored official APK identity"):
        prepare_resources._prepare_inputs(resources, cache, expected_apk=(identity["size"], identity["sha256"]))
    assert prior.read_bytes() == b"an existing cache file"
    assert list(cache.iterdir()) == [prior]


def test_production_defaults_and_resource_override_are_checkout_local(monkeypatch, tmp_path):
    monkeypatch.delenv("STARFALL_RESOURCE_ROOT", raising=False)
    inputs = build.production_inputs()
    assert inputs.source == build.ROOT / ".local/inputs/mumu-official-2.0.0-build23.apk"
    assert inputs.stage_root == build.ROOT / "resources/game/frozen"
    assert inputs.stub.is_relative_to(build.ROOT / ".local")
    monkeypatch.setenv("STARFALL_RESOURCE_ROOT", str(tmp_path))
    assert build.production_inputs().stage_root == tmp_path / "frozen"
    assert build.production_inputs().source == inputs.source


def test_standard_sdk_lookup_supports_environment_overrides(monkeypatch, tmp_path):
    from tools import build_host

    for name in ("STARFALL_ANDROID_SDK", "ANDROID_HOME", "ANDROID_SDK_ROOT"):
        monkeypatch.delenv(name, raising=False)
    monkeypatch.setenv("ANDROID_HOME", str(tmp_path / "standard"))
    assert build_host.android_sdk() == tmp_path / "standard"
    monkeypatch.setenv("STARFALL_ANDROID_SDK", str(tmp_path / "override"))
    assert build_host.android_sdk() == tmp_path / "override"


def test_legacy_stage_reads_missing_base_files_from_fixed_apk(tiny_resources, tmp_path):
    resources, _, _, bundle = tiny_resources
    source = tmp_path / "base.apk"
    player = b"original PlayerAssets data"
    with zipfile.ZipFile(source, "w") as archive:
        archive.writestr("assets/PlayerAssets/versions.json", player)
    bundle.with_name("versions.json").write_bytes(b"frozen versions")
    bundle.rename(bundle.parent.parent / build.STUB_RESOURCE)
    rows = {"PlayerAssets/versions.json": player, "Bundles/versions.json": b"frozen versions",
            build.STUB_RESOURCE: b"frozen contents"}
    manifest = json.dumps({"version": 1, "snapshot_timestamp": build.RESOURCE_VERSION,
                           "files": [{"path": name, "size": len(data),
                                      "md5": hashlib.md5(data, usedforsecurity=False).hexdigest()}
                                     for name, data in rows.items()]})
    fixed = build.FixedInputs(0, "", 1, len(player), 2, len(b"frozen versionsfrozen contents"), 0, 0)
    stage = resources / "frozen"
    result = build.read_stage(stage, manifest, fixed, player_apk=source)
    assert result["PlayerAssets/versions.json"].sha256 == hashlib.sha256(player).hexdigest()
    assert sorted(path.name for path in stage.iterdir()) == ["Bundles", "staging-manifest.json"]


def test_reference_translates_only_the_version_and_instruction_opcodes():
    from tools.prepare_resources import _host_lua

    # Lua 5.4's stripped compilation of `return 42`, with the four instructions
    # encoded with client opcodes and the version byte omitted in the TextAsset.
    header = bytes.fromhex("00 19930d0a1a0a 040808 7856000000000000 0000000000287740")
    function = bytes.fromhex("01 80 80 80 00 01 02 84")
    debug = bytes.fromhex("80 81 010000 80 80 80 80 80")
    client_code = bytes.fromhex("17000000 10801480 02000201 02000101")
    stock_code = bytes.fromhex("51000000 01801480 46000201 46000101")
    original = b"\x1bLua" + header + function + client_code + debug
    expected = b"\x1bLua\x54" + header + function + stock_code + debug
    assert _host_lua(original) == expected
    with pytest.raises(ValueError, match="truncated"):
        _host_lua(original[:-1])
    text = b"return 'unchanged Lua text'"
    assert _host_lua(text) == text
