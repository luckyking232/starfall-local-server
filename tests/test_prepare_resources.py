import hashlib
import json
import os
import sys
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


def fixture_identity(resources, inventory):
    apk = inventory["officialApk"]
    return {"expected_apk": (apk["size"], apk["sha256"]),
            "expected_inventory_sha256": hashlib.sha256((resources / "inventory.json").read_bytes()).hexdigest()}


def test_preparation_restores_small_verified_input_and_repairs_bad_cache(tiny_resources, tmp_path):
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, source, _ = tiny_resources
    cache = tmp_path / "with spaces" / "inputs"
    identity = fixture_identity(resources, inventory)
    result = _prepare_inputs(resources, cache, **identity)
    assert result.parent == cache
    assert result.read_bytes() == source.read_bytes()
    result.write_bytes(b"damaged cache")
    assert _prepare_inputs(resources, cache, **identity) == result
    assert result.read_bytes() == source.read_bytes()


@pytest.fixture
def directory_resources(tiny_resources):
    from tools import apk_directory

    resources, inventory, source, _ = tiny_resources
    manifest = resources / inventory["officialApk"]["manifest"]
    for part in manifest.parent.iterdir():
        part.unlink()
    manifest.parent.rmdir()
    with zipfile.ZipFile(source, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        archive.writestr("assets/client.dat", b"original fixture payload" * 170)
    oracle = source.read_bytes()
    identity = (len(oracle), hashlib.sha256(oracle).hexdigest())
    apk_directory.export_apk(source, manifest.parent, expected_identity=identity)
    inventory["schema"] = 2
    inventory["officialApk"].update(size=identity[0], sha256=identity[1])
    inventory["files"] = [{"path": path.relative_to(resources).as_posix(), "size": path.stat().st_size,
                           "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
                          for path in sorted(resources.rglob("*")) if path.is_file() and path.name != "inventory.json"]
    json_file(resources / "inventory.json", inventory)
    source.unlink()
    return resources, inventory, oracle, manifest


def test_preparation_restores_schema2_directory_and_reuses_valid_cache(directory_resources, tmp_path, monkeypatch):
    from tools import apk_directory
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, oracle, _ = directory_resources
    identity = fixture_identity(resources, inventory)
    cache = tmp_path / "inputs"
    result = _prepare_inputs(resources, cache, **identity)
    old_mtime = result.stat().st_mtime_ns
    assert result.read_bytes() == oracle
    assert _prepare_inputs(resources, cache, **identity) == result
    assert result.stat().st_mtime_ns == old_mtime
    result.write_bytes(b"damaged prior output")

    restore = apk_directory.restore_apk

    def restore_to_new_output(path, output, *, expected_identity):
        assert output != result
        assert not output.exists()
        assert result.read_bytes() == b"damaged prior output"
        return restore(path, output, expected_identity=expected_identity)

    monkeypatch.setattr(apk_directory, "restore_apk", restore_to_new_output)
    assert _prepare_inputs(resources, cache, **identity) == result
    assert result.read_bytes() == oracle


@pytest.mark.parametrize("damage", ["missing inventory row", "extra physical file", "missing input", "corrupt input"])
def test_schema2_rejects_bad_inputs_even_with_valid_cache(directory_resources, tmp_path, damage):
    from tools.prepare_resources import _prepare_inputs
    from tools.project_inputs import APK_NAME

    resources, inventory, oracle, manifest = directory_resources
    cache = tmp_path / "inputs"
    cache.mkdir()
    output = cache / APK_NAME
    output.write_bytes(oracle)
    logical_input = manifest.parent / "apk/assets/client.dat"
    if damage == "missing inventory row":
        inventory["files"] = [row for row in inventory["files"] if not row["path"].endswith("client.dat")]
        json_file(resources / "inventory.json", inventory)
    elif damage == "extra physical file":
        logical_input.with_name("extra").write_bytes(b"unlisted data")
    elif damage == "missing input":
        logical_input.unlink()
    else:
        logical_input.write_bytes(b"corrupt old input")
    with pytest.raises(ValueError, match="inventory|unlisted|missing|mismatch"):
        _prepare_inputs(resources, cache, **fixture_identity(resources, inventory))
    assert output.read_bytes() == oracle
    assert list(cache.iterdir()) == [output]


@pytest.mark.parametrize("damage", ["changed bundle", "unlisted bundle", "missing inventory row", "foreign version"])
def test_preparation_rejects_damaged_inventory(tiny_resources, tmp_path, damage):
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, _, bundle = tiny_resources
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
        _prepare_inputs(resources, cache, **fixture_identity(resources, inventory))
    assert not cache.exists()


def test_production_preparation_rejects_foreign_apk_identity(tiny_resources, tmp_path):
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, _, _ = tiny_resources
    with pytest.raises(ValueError, match="official APK identity"):
        _prepare_inputs(resources, tmp_path / "inputs",
                        expected_inventory_sha256=fixture_identity(resources, inventory)["expected_inventory_sha256"])


def test_preparation_defaults_to_the_fixed_inventory_pin(tiny_resources, tmp_path):
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, _, _ = tiny_resources
    identity = fixture_identity(resources, inventory)
    with pytest.raises(ValueError, match="fixed resource inventory SHA-256"):
        _prepare_inputs(resources, tmp_path / "inputs", expected_apk=identity["expected_apk"])


def test_preparation_rejects_a_reissued_inventory_under_the_same_version(tiny_resources, tmp_path):
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, _, _ = tiny_resources
    identity = fixture_identity(resources, inventory)
    path = resources / "inventory.json"
    path.write_bytes(path.read_bytes() + b"\n")
    with pytest.raises(ValueError, match="fixed resource inventory SHA-256"):
        _prepare_inputs(resources, tmp_path / "inputs", **identity)


def test_preparation_checks_the_restored_identity_before_publication(tiny_resources, tmp_path, monkeypatch):
    from tools import prepare_resources
    from tools.project_inputs import APK_NAME

    resources, inventory, _, _ = tiny_resources
    identity = fixture_identity(resources, inventory)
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
        prepare_resources._prepare_inputs(resources, cache, **identity)
    assert prior.read_bytes() == b"an existing cache file"
    assert list(cache.iterdir()) == [prior]


def link_directory(target, path):
    try:
        if os.name == "nt":
            import _winapi

            _winapi.CreateJunction(str(target), str(path))
        else:
            path.symlink_to(target, target_is_directory=True)
    except PermissionError as error:
        pytest.skip(f"test environment cannot create directory redirects: {error}")
    assert path.resolve() == target.resolve()


@pytest.mark.parametrize("redirect", ["reference root", "reference member"])
def test_reference_output_redirect_preserves_frozen_input(tiny_resources, tmp_path, monkeypatch, redirect):
    from tools import prepare_resources

    resources, _, _, bundle = tiny_resources
    before = bundle.read_bytes()
    output = tmp_path / "reference"
    if redirect == "reference root":
        link_directory(bundle.parent, output)
    else:
        output.mkdir()
        link_directory(bundle.parent, output / "Proto.lua")

    def reference_bundle(path, _digest, _modules):
        return {"GlobalConst.lua": b"derived data", "Proto.lua": b"derived data"} if path.name.startswith("a382") else {}

    monkeypatch.setattr(prepare_resources, "_read_reference_bundle", reference_bundle)
    with pytest.raises(ValueError, match="reference output"):
        prepare_resources._prepare_reference(resources / "frozen", output)
    assert bundle.read_bytes() == before
    assert list(bundle.parent.iterdir()) == [bundle]
    assert not (output / "GlobalConst.lua").exists()


def test_cli_checks_reference_output_before_any_cache_write(tiny_resources, tmp_path, monkeypatch, capsys):
    from tools import prepare_resources

    resources, _, _, bundle = tiny_resources
    cache = tmp_path / "inputs"
    monkeypatch.setattr(prepare_resources.inputs, "REFERENCE_ROOT", bundle.parent)
    monkeypatch.setattr(sys, "argv", ["prepare_resources", "--resource-root", str(resources), "--cache-root", str(cache)])
    before = bundle.read_bytes()
    with pytest.raises(SystemExit, match="1"):
        prepare_resources.main()
    assert "reference output" in capsys.readouterr().err
    assert not cache.exists()
    assert bundle.read_bytes() == before


@pytest.mark.parametrize("overlap", ["ancestor", "junction"])
def test_preparation_rejects_cache_overlap(tiny_resources, tmp_path, overlap):
    from tools import prepare_resources
    from tools.project_inputs import APK_NAME

    resources, inventory, _, bundle = tiny_resources
    before = bundle.read_bytes()
    cache = tmp_path
    if overlap == "junction":
        cache = tmp_path / "cache"
        link_directory(bundle.parent, cache)
    with pytest.raises(ValueError, match="APK cache.*(?:overlap|outside|redirect)"):
        prepare_resources._prepare_inputs(resources, cache, **fixture_identity(resources, inventory))
    assert not (cache / APK_NAME).exists()
    assert bundle.read_bytes() == before


@pytest.mark.skipif(os.name != "nt", reason="uses Windows path aliases")
@pytest.mark.parametrize("spelling", ["trailing dot", "trailing space", "extended prefix"])
def test_preparation_rejects_windows_alias_of_resource_ancestor(tiny_resources, spelling):
    from test_apk_directory import windows_alias
    from tools.prepare_resources import _prepare_inputs

    resources, inventory, _, _ = tiny_resources
    cache = windows_alias(resources, spelling) / "missing" / "inputs"
    original_paths = set(resources.rglob("*"))
    with pytest.raises(ValueError, match="APK cache.*overlap"):
        _prepare_inputs(resources, cache, **fixture_identity(resources, inventory))
    assert set(resources.rglob("*")) == original_paths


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
