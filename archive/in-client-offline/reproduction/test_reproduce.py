import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

import pytest

import reproduce


ROOT = Path(__file__).resolve().parent


def command(work, *args):
    return subprocess.run(
        [sys.executable, str(ROOT / 'reproduce.py'), '--work', str(work), *args],
        capture_output=True, text=True, encoding='utf-8',
    )


def test_bootstrap_recreates_exact_updateinfo_and_public_fixtures(tmp_path):
    work = tmp_path / 'work with spaces'
    result = command(work, 'bootstrap')
    assert result.returncode == 0, result.stderr
    snapshot = work / 'resources/134405862109014364'
    update = (snapshot / 'updateinfo.json').read_bytes()
    assert len(update) == 534 and update.count(b'\r\n') == 17
    assert hashlib.sha256(update).hexdigest() == '455d4e48ac21fccb5aafd338fc4388568d1a997ec807ecd4d4a3e4fd6fd99836'
    assert (work / 'companion/app/src/main/assets/updateinfo.json').read_bytes() == update
    profile_file = work / 'build/profile.synthetic.json'
    envelope = json.loads(profile_file.read_bytes())
    assert envelope['schema_version'] == envelope['revision'] == 1
    profile = envelope['profile']
    assert profile['localMail']['mailUid'] == 9007199254740993
    assert len(profile['cardList']) == 41
    assert profile['prepare']['@n:10000']['cardUid2Pos']['@n:800000000000000009'] == 101
    assert 620_000 < profile_file.stat().st_size < 660_000
    mail = json.loads((work / 'profiles/local-mail.json').read_bytes())
    assert mail['items'] == [{'itemId': 21000002, 'count': 120}, {'itemId': 21100001, 'count': 10}]
    assert command(work, 'bootstrap').returncode == 0


def test_bootstrap_refuses_existing_unowned_directory(tmp_path):
    existing = tmp_path / 'occupied'
    existing.mkdir()
    (existing / 'profile.json').write_bytes(b'preserve me')
    result = command(existing, 'bootstrap')
    assert result.returncode != 0
    assert 'non-empty' in result.stderr
    assert list(existing.iterdir()) == [existing / 'profile.json']


def test_prepare_missing_cache_disables_network(tmp_path):
    result = command(tmp_path / 'work', 'prepare', '--only', 'modules', '--offline')
    assert result.returncode != 0
    assert 'versions-cdn.json' in result.stderr and '--offline' in result.stderr


def test_stage_requires_validated_work_inputs(tmp_path):
    work = tmp_path / 'work'
    result = command(work, 'stage-device-payload', '--working-source', '--offline')
    assert result.returncode != 0
    assert 'run full prepare before staging' in result.stderr
    assert not (work / 'build/device-payload').exists()


def test_import_validates_frozen_capture_bytes_without_requiring_optional_coverage(tmp_path):
    original = tmp_path / 'capture'
    original.mkdir()
    responses = []
    for name in ('EnterGameRsp', 'GetSceneInfoRsp', 'GetAllCardsRsp'):
        entry = {'response': name, 'ret_code': 0}
        for kind in ('body', 'message'):
            name_on_disk = f'{name}.{kind}.pb'
            data = (name + kind).encode('ascii')
            (original / name_on_disk).write_bytes(data)
            entry.update({f'{kind}_file': name_on_disk, f'{kind}_bytes': len(data),
                          f'{kind}_sha256': hashlib.sha256(data).hexdigest()})
        responses.append(entry)
    manifest = {'resource_version': '134405862109014364', 'responses': responses}
    (original / 'manifest.json').write_text(json.dumps(manifest), encoding='utf-8')
    work = tmp_path / 'work'
    result = command(work, 'import-existing-archive', '--archive', str(original), '--output', 'build/import')
    assert result.returncode == 0, result.stderr
    assert (work / 'build/import/EnterGameRsp.pb').read_bytes() == b'EnterGameRspbody'
    responses[0]['message_file'] = '../outside.pb'
    (original / 'manifest.json').write_text(json.dumps(manifest), encoding='utf-8')
    result = command(work, 'import-existing-archive', '--archive', str(original), '--output', 'build/rejected')
    assert result.returncode != 0
    assert 'unsafe capture path' in result.stderr
    assert not (work / 'build/rejected').exists()


@pytest.fixture
def small_device_stage(tmp_path, monkeypatch):
    # Exercise the real payload assembly, filesystem and manifest validation. Only the
    # original 4 GB resource preparation and external Android/Lua tools are substituted.
    monkeypatch.syspath_prepend(str(ROOT.parent / 'source'))
    from tools import android_resources, arena_runtime_assets, original_lua_bundle

    work = reproduce.Work(reproduce.parser().parse_args([
        '--work', str(tmp_path / 'work'), 'stage-device-payload', '--working-source', '--offline',
    ]))
    name = original_lua_bundle.ORIGINAL_BUNDLE_MD5 + '.bundle'
    base = work.root / 'build/device-base'
    stub = work.root / 'build/override' / name
    native = work.root / f'build/arena-assets/{reproduce.SNAPSHOT}'
    prepared = work.root / 'build/repro-prepared.json'
    prepared.parent.mkdir(parents=True)
    prepared.touch()
    stub_bytes = b'x' * 7_897_630
    mutable_inputs = {
        stub: ('Bundles/' + name, stub_bytes),
        native / 'Physics.lua': (f'StarfallOffline/arena-assets/{reproduce.SNAPSHOT}/Physics.lua', b'original native'),
        native / 'provenance.json': (f'StarfallOffline/arena-assets/{reproduce.SNAPSHOT}/provenance.json', b'provenance'),
        base / 'Bundles/versions.json': ('Bundles/versions.json', b'original versions'),
    }
    for path, (_, content) in mutable_inputs.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)

    index = {'files': [
        {'path': 'Bundles/' + name, 'size': len(stub_bytes)},
        {'path': 'Bundles/versions.json', 'size': len(b'original versions')},
    ]}
    work.tools['java'] = 'mock-signer'
    monkeypatch.setattr(work, 'windows_tools', lambda **options: None)
    monkeypatch.setattr(work, 'sdk_and_cert', lambda: None)
    monkeypatch.setattr(work, 'apk', lambda: tmp_path / 'original.apk')
    monkeypatch.setattr(work, 'run', lambda *args, **options: reproduce.APK_CERT_SHA.encode('ascii'))
    monkeypatch.setattr(work, 'extract_player_assets', lambda apk: tmp_path / 'PlayerAssets')
    monkeypatch.setattr(work, 'release_sources', lambda: (None, {'patches/offline.lua': b'local test = true'}))
    monkeypatch.setattr(android_resources, 'stage', lambda *args: index)
    monkeypatch.setattr(android_resources, 'verify_staging', lambda *args, **options: {'ok': True})
    monkeypatch.setattr(arena_runtime_assets, 'export_native_assets', lambda *args: (native, {}))
    monkeypatch.setattr(reproduce, 'STUB_SHA', hashlib.sha256(stub_bytes).hexdigest())
    monkeypatch.setattr(work, 'py', lambda *args: Path(args[-1]).write_bytes(stub_bytes))
    return work, stub, mutable_inputs


def test_staged_material_and_manifest_survive_transient_overwrites(small_device_stage):
    work, _, mutable_inputs = small_device_stage
    work.stage_device_payload()
    payload = work.root / work.args.output
    manifest_bytes = (payload / 'manifest.json').read_bytes()

    for source in mutable_inputs:
        source.write_bytes(b'interrupted rebuild')

    assert (payload / 'manifest.json').read_bytes() == manifest_bytes
    for relative, expected in mutable_inputs.values():
        assert (payload / 'files' / relative).read_bytes() == expected
    work.verify_payload(payload)


def test_patch_failure_preserves_an_already_linked_override(small_device_stage, monkeypatch):
    work, stub, _ = small_device_stage
    stub.write_bytes(b'old exported bytes')
    previous = work.root / 'legacy-export.bundle'
    os.link(stub, previous)

    def interrupted(*args):
        Path(args[-1]).write_bytes(b'interrupted rebuild')
        raise OSError('compiler interrupted')

    monkeypatch.setattr(work, 'py', interrupted)
    with pytest.raises(OSError, match='compiler interrupted'):
        work.stage_device_payload()
    assert previous.read_bytes() == b'old exported bytes'
    assert not (work.root / work.args.output).exists()
