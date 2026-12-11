import errno
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

import pytest

import reproduce


ROOT = Path(__file__).resolve().parent
ARENA_INDEX = 'patches/lua/OfflineArenaModules.lua'
SEED_NAMES = ('EnterGameRsp', 'GetSceneInfoRsp', 'GetSceneInfoHomeRsp', 'GetChapterStageRsp',
              'GetAllCardsRsp', 'GetItemsRsp', 'GetCardAllTeamRsp')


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


@pytest.fixture
def sdk_without_unzip(tmp_path):
    if sys.platform != 'win32':
        pytest.skip('requires the frozen Windows JDK and Git Bash')
    bash = Path(os.environ.get('GIT_BASH', Path(os.environ['ProgramFiles']) / 'Git/bin/bash.exe'))
    jar = shutil.which('jar')
    assert bash.is_file() and jar, 'install the locked Git Bash and JDK for the Windows SDK tests'
    jdk = Path(jar).resolve().parent.parent
    workspace = tmp_path / 'SDK work with spaces'
    workspace.mkdir()
    args = reproduce.parser().parse_args([
        '--work', str(workspace), '--git-bash', str(bash), '--jdk', str(jdk), 'build-bridge', '--offline',
    ])
    work = reproduce.Work(args)
    allowed = ('uname', 'cygpath', 'dirname', 'mkdir', 'stat', 'sha1sum', 'sha256sum',
               'awk', 'rm', 'find', 'head', 'mv', 'touch')
    startup = tmp_path / 'restricted-bash-env.sh'
    startup.write_text('PATH=/frozen-sdk-test-no-tools\n'
                       + ''.join(f'hash -p /usr/bin/{tool}.exe {tool}\n' for tool in allowed),
                       encoding='ascii', newline='\n')
    work.env['BASH_ENV'] = startup.as_posix()
    system = work.run(bash, '-c', 'uname -s && command -v cygpath && ! command -v unzip', capture=True)
    assert b'MINGW' in system or b'MSYS' in system
    return work, Path(jar).resolve()


def test_windows_tool_probe_accepts_git_bash_without_unzip(sdk_without_unzip):
    work, jar = sdk_without_unzip
    work.windows_tools(bridge=True)
    assert work.tools['jar'] == jar


@pytest.fixture
def synthetic_sdk(sdk_without_unzip):
    work, jar = sdk_without_unzip
    script = ROOT.parent / 'source/tools/fetch-android-sdk.sh'
    source = script.read_text(encoding='utf-8')
    vendor = work.root / 'tools/vendor/android-sdk'
    archives = vendor / 'archives'
    archives.mkdir(parents=True)
    components = {
        'build-tools_r35_windows.zip': ('android-15/lib/d8.jar', 'build-tools/35.0.0/lib/d8.jar', b'synthetic D8'),
        'platform-35_r02.zip': ('android-35/android.jar', 'platforms/android-35/android.jar', b'synthetic SDK'),
    }
    expected = {}
    for name, (entry, target, data) in components.items():
        archive = archives / name
        with ZipFile(archive, 'w', compression=ZIP_DEFLATED) as output:
            output.writestr(entry, data)
        sha1 = reproduce.digest(archive, 'sha1')
        source, count = re.subn(rf'(\|{re.escape(name)}\|)\d+\|[0-9a-f]{{40}}(\|)',
                                rf'\g<1>{archive.stat().st_size}|{sha1}\g<2>', source)
        assert count == 1
        expected[vendor / target] = data
    (work.root / 'tools' / script.name).write_text(source, encoding='utf-8', newline='\n')
    command = (work.args.git_bash, 'tools/fetch-android-sdk.sh', jar)
    return work, vendor, archives, command, expected


def test_sdk_extracts_and_reuses_verified_zip_without_unzip(synthetic_sdk):
    work, vendor, _, command, expected = synthetic_sdk
    work.run(*command)
    assert {path: path.read_bytes() for path in expected} == expected
    assert not (vendor / '.extract-tmp').exists()
    marker_paths = list(vendor.glob('*/*/.extracted-*'))
    assert len(marker_paths) == 2
    marker_times = {path: path.stat().st_mtime_ns for path in marker_paths}
    work.run(*command)
    assert {path: path.stat().st_mtime_ns for path in marker_paths} == marker_times


def test_sdk_rejects_wrong_hash_before_extracting_or_replacing_target(synthetic_sdk):
    work, vendor, archives, command, _ = synthetic_sdk
    bad = archives / 'build-tools_r35_windows.zip'
    payload = bytearray(bad.read_bytes())
    payload[-1] ^= 1
    bad.write_bytes(payload)
    existing = vendor / 'build-tools/35.0.0/keep.txt'
    existing.parent.mkdir(parents=True)
    existing.write_bytes(b'existing output')
    with pytest.raises(subprocess.CalledProcessError) as raised:
        work.run(*command, capture=True)
    assert '校验失败' in raised.value.output.decode('utf-8')
    assert existing.read_bytes() == b'existing output'
    assert not (vendor / '.extract-tmp').exists()
    assert not list(vendor.glob('*/*/.extracted-*'))


def make_capture(tmp_path):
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
    return original, manifest


def test_import_validates_frozen_capture_bytes_without_requiring_optional_coverage(tmp_path):
    original, manifest = make_capture(tmp_path)
    responses = manifest['responses']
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


@pytest.mark.parametrize('relative', [
    'build/a-published-material/files/nested/archive',
    'build/device-base/private/archive',
    'build/repro-support/private/archive',
    'companion/build/private/archive',
    'resources/cached/private/archive',
    'patches/lua/private/archive',
])
def test_archive_import_rejects_protected_output_before_writes(tmp_path, relative):
    original, _ = make_capture(tmp_path)
    work = tmp_path / 'work'
    assert command(work, 'bootstrap').returncode == 0
    published = work / 'build/a-published-material'
    (published / 'files').mkdir(parents=True)
    (published / 'files/marker').write_bytes(b'first payload')
    (published / 'manifest.json').write_bytes(b'{"files": []}')
    result = command(work, 'import-existing-archive', '--archive', str(original), '--output', relative)
    assert result.returncode != 0 and '--output' in result.stderr
    assert (published / 'files/marker').read_bytes() == b'first payload'
    assert (published / 'manifest.json').read_bytes() == b'{"files": []}'
    assert not (work / relative).exists()


def test_archive_import_keeps_documented_nested_build_destination(tmp_path):
    original, _ = make_capture(tmp_path)
    work = tmp_path / 'work'
    relative = 'build/private-import/StarfallOffline/archive'
    result = command(work, 'import-existing-archive', '--archive', str(original), '--output', relative)
    assert result.returncode == 0, result.stderr
    assert (work / relative / 'EnterGameRsp.pb').read_bytes() == b'EnterGameRspbody'
    assert list(work.iterdir()) == [work / 'build']


def test_archive_import_preserves_capture_in_bootstrap_support_directory(tmp_path):
    work = tmp_path / 'work'
    assert command(work, 'bootstrap').returncode == 0
    original, manifest = make_capture(tmp_path)
    source = work / 'build/repro-support'
    entry = manifest['responses'][0]
    body = original / entry['body_file']
    entry['body_file'] = 'headless_compat.lua'
    body.rename(original / entry['body_file'])
    manifest_file = original / 'manifest.json'
    manifest_file.write_bytes(reproduce.encoded_json(manifest))
    before = {path.name: path.read_bytes() for path in original.iterdir()}
    for name, data in before.items():
        (source / name).write_bytes(data)

    relative = 'build/private-import/StarfallOffline/archive'
    result = command(work, 'import-existing-archive', '--archive', str(source), '--output', relative)

    assert {name: (source / name).read_bytes() for name in before} == before
    assert result.returncode == 0, result.stderr
    for entry in manifest['responses']:
        assert (work / relative / f'{entry["response"]}.pb').read_bytes() == before[entry['body_file']]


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
    native_bytes = {
        'Physics.lua': b'\x1bLua\x00original native',
        'Config.lua': b'\x1bLua\x00original config',
        'BaseMonsterPart1.lua': b'\x1bLua\x00original split',
    }
    native_rows = []
    for filename, data in native_bytes.items():
        bundle = arena_runtime_assets.LOGIC if filename == 'Physics.lua' else arena_runtime_assets.CONFIG
        md5, size = arena_runtime_assets.BUNDLES[bundle]
        native_rows.append({'name': filename, 'bundle': bundle, 'bundleMd5': md5, 'bundleBytes': size,
                            'nativeBytes': len(data), 'nativeSha256': hashlib.sha256(data).hexdigest()})
    provenance = reproduce.encoded_json({
        'snapshot': int(reproduce.SNAPSHOT), 'source': 'Official Android AssetBundle TextAsset.m_Script bytes',
        'moduleCount': len(native_bytes), 'nativeBytesTotal': sum(map(len, native_bytes.values())),
        'modules': native_rows,
    })
    prepared = work.root / 'build/repro-prepared.json'
    prepared.parent.mkdir(parents=True)
    prepared.touch()
    stub_bytes = b'x' * 7_897_630
    packed = 'a' * 32
    packed_bytes = reproduce.encoded_json({'data': [{'key': packed}]})
    version_bytes = b'original versions'
    mutable_inputs = {
        stub: ('Bundles/' + name, stub_bytes),
        native / 'Physics.lua': (f'StarfallOffline/arena-assets/{reproduce.SNAPSHOT}/Physics.lua', native_bytes['Physics.lua']),
        native / 'provenance.json': (f'StarfallOffline/arena-assets/{reproduce.SNAPSHOT}/provenance.json', provenance),
        base / 'Bundles/versions.json': ('Bundles/versions.json', version_bytes),
    }
    for path, (_, content) in mutable_inputs.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)

    for filename, content in native_bytes.items():
        (native / filename).write_bytes(content)
    (base / 'PlayerAssets').mkdir()
    (base / 'PlayerAssets/playerassets.json').write_bytes(packed_bytes)
    (base / 'PlayerAssets/playerassets.assets').write_bytes(b'original packed archive')
    (base / 'PlayerAssets/versions.json').write_bytes(b'original APK version')
    player_assets = {path.name: (path.stat().st_size, reproduce.digest(path, 'md5'))
                     for path in (base / 'PlayerAssets').iterdir()}
    monkeypatch.setattr(reproduce, 'APK_PLAYER_ASSETS', player_assets, raising=False)
    monkeypatch.setattr(reproduce, 'VERSION_SHA', hashlib.sha256(version_bytes).hexdigest())
    work.frozen = {
        'bundles': [{'hash': name.removesuffix('.bundle'), 'size': len(stub_bytes)}, {'hash': packed, 'size': 42}],
        'update_info': {'size': len(version_bytes), 'hash': hashlib.md5(version_bytes).hexdigest()},
        'version_data': {'data': []}, 'catalog_remote_names': {},
    }
    index = {'files': [
        {'path': 'Bundles/' + name, 'size': len(stub_bytes)},
        {'path': 'Bundles/versions.json', 'size': len(version_bytes)},
        *[{'path': 'PlayerAssets/' + name, 'size': size} for name, (size, _) in player_assets.items()],
    ]}
    work.tools['java'] = 'mock-signer'
    monkeypatch.setattr(work, 'windows_tools', lambda **options: None)
    monkeypatch.setattr(work, 'sdk_and_cert', lambda: None)
    monkeypatch.setattr(work, 'apk', lambda: tmp_path / 'original.apk')
    monkeypatch.setattr(work, 'run', lambda *args, **options: reproduce.APK_CERT_SHA.encode('ascii'))
    monkeypatch.setattr(work, 'extract_player_assets', lambda apk: tmp_path / 'PlayerAssets')
    index_bytes = b'-- index\nreturn {\n  logic = [[\nPhysics\n]],\n  config = [[\nConfig\n]],\n  monsterParts = [[\n1\n]],\n}\n'
    lua_sources = {'patches/offline.lua': b'local test = true',
                   'patches/lua/OfflineBootstrap.lua': b'return {}',
                   ARENA_INDEX: index_bytes}
    for relative, content in lua_sources.items():
        path = work.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
    monkeypatch.setattr(arena_runtime_assets, 'MODULE_INDEX', work.root / ARENA_INDEX)
    monkeypatch.setattr(android_resources, 'stage', lambda *args: index)
    monkeypatch.setattr(android_resources, 'verify_staging', lambda *args, **options: {'ok': True})
    monkeypatch.setattr(arena_runtime_assets, 'export_native_assets', lambda *args, **kwargs: (native, {}))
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


@pytest.mark.parametrize('option,relative', [
    ('--apk', 'companion/build/official.apk'),
    ('--sdk-cache', 'tools/vendor/android-sdk/.extract-tmp'),
    ('--lua', 'companion/tests/build/lua54.exe'),
    ('--luac', 'tools/vendor/android-sdk/build-tools/35.0.0/luac54.exe'),
    ('--llvm-bin', 'companion/build/llvm/bin'),
    ('--jdk', 'companion/build/jdk'),
    ('--git-bash', 'companion/build/bash.exe'),
])
def test_global_read_only_inputs_cannot_overlap_work(tmp_path, option, relative):
    work = tmp_path / 'work'
    path = work / relative
    path.parent.mkdir(parents=True)
    path.write_bytes(b'preserve read-only input')
    args = reproduce.parser().parse_args(['--work', str(work), option, str(path), 'bootstrap'])
    with pytest.raises(reproduce.ReproductionError, match=option):
        reproduce.Work(args)
    assert path.read_bytes() == b'preserve read-only input'


@pytest.mark.parametrize('relative', ['build/device-payload/files/nested-new', 'companion/build/next',
                                      'build/repro-support', 'build/repro-protocol'])
def test_stage_rejects_protected_output_before_touching_material(small_device_stage, monkeypatch, relative):
    work, _, _ = small_device_stage
    work.stage_device_payload()
    previous = work.root / work.args.output
    first = (previous / 'manifest.json').read_bytes()
    protected = work.root / 'companion/build/helper.txt'
    protected.parent.mkdir(parents=True)
    protected.write_bytes(b'existing bridge output')
    work.args.output = Path(relative)
    touched = []
    monkeypatch.setattr(work, 'windows_tools', lambda **options: touched.append('started'))
    with pytest.raises(reproduce.ReproductionError, match='--output'):
        work.stage_device_payload()
    assert not touched
    assert protected.read_bytes() == b'existing bridge output'
    assert (previous / 'manifest.json').read_bytes() == first
    assert not (work.root / relative).exists()
    work.verify_payload(previous)


def test_missing_public_manifest_requires_explicit_checkout(tmp_path, monkeypatch):
    archive = tmp_path / 'public-tree'
    source = archive / 'source'
    source.mkdir(parents=True)
    (source / 'unlisted-private-fixture.txt').write_bytes(b'unlisted synthetic fixture')
    monkeypatch.setattr(reproduce, 'ARCHIVE', archive)
    dest = tmp_path / 'work'
    args = reproduce.parser().parse_args(['--work', str(dest), 'bootstrap'])
    work = reproduce.Work(args)
    with pytest.raises(reproduce.ReproductionError, match='SOURCE_MANIFEST.json'):
        work.copy_sources(source)
    assert not dest.exists()
    args.from_checkout = True
    work.copy_sources(source)
    assert (dest / 'unlisted-private-fixture.txt').read_bytes() == b'unlisted synthetic fixture'


@pytest.mark.parametrize('has_native_cache', [False, True])
def test_git_lua_index_selects_physical_modules_with_or_without_work_cache(
        small_device_stage, monkeypatch, has_native_cache):
    work, _, _ = small_device_stage
    from tools import arena_runtime_assets

    work.args.working_source = False
    work.args.revision = '7' * 40
    working = work.root / ARENA_INDEX
    release = {p.relative_to(work.root).as_posix(): p.read_bytes()
               for p in (work.root / 'patches').rglob('*.lua')}
    monkeypatch.setattr(work, 'git_sources', lambda revision: (revision, release))
    working.write_bytes(release[ARENA_INDEX].replace(b'Physics\n', b'DifferentPhysics\n'))
    native = work.root / f'build/arena-assets/{reproduce.SNAPSHOT}'
    exported = native
    if not has_native_cache:
        exported = work.root / 'build/fixture-original-native'
        native.rename(exported)
    actual = []

    def export(snapshot, root, **options):
        assert native.exists() == has_native_cache
        actual.append(options.get('modules') or arena_runtime_assets.read_module_index())
        return exported, {}

    monkeypatch.setattr(arena_runtime_assets, 'export_native_assets', export)
    work.stage_device_payload()
    assert actual[0] == {'Physics.lua': arena_runtime_assets.LOGIC, 'Config.lua': arena_runtime_assets.CONFIG,
                         'BaseMonsterPart1.lua': arena_runtime_assets.CONFIG}
    assert (work.root / work.args.output / 'files/StarfallOffline/lua/OfflineArenaModules.lua').read_bytes() == release[ARENA_INDEX]


@pytest.mark.parametrize('error', [errno.EXDEV, errno.EPERM, errno.ENOTSUP])
def test_stage_copies_original_base_when_hard_links_unavailable(small_device_stage, monkeypatch, error):
    work, _, _ = small_device_stage

    def unavailable(*args):
        raise OSError(error, 'hard links unavailable')

    monkeypatch.setattr(reproduce.os, 'link', unavailable)
    work.stage_device_payload()
    source = work.root / 'build/device-base/PlayerAssets/playerassets.assets'
    copy = work.root / work.args.output / 'files/PlayerAssets/playerassets.assets'
    assert source.read_bytes() == copy.read_bytes() == b'original packed archive'
    assert not source.samefile(copy)


@pytest.mark.skipif(sys.platform != 'win32', reason='requires native Windows error codes')
@pytest.mark.parametrize('winerror', [1, 50])
def test_copy_fallback_for_native_windows_link_errors(tmp_path, monkeypatch, winerror):
    import ctypes

    failure = ctypes.WinError(winerror)
    assert failure.winerror == winerror and failure.errno == errno.EINVAL
    source = tmp_path / 'original.bundle'
    destination = tmp_path / 'material.bundle'
    source.write_bytes(b'original bytes')

    def unsupported(*args):
        raise failure

    monkeypatch.setattr(reproduce.os, 'link', unsupported)
    reproduce.link_or_copy_original(source, destination)
    assert source.read_bytes() == destination.read_bytes() == b'original bytes'
    assert not source.samefile(destination)


def test_copy_fallback_propagates_generic_invalid_argument(tmp_path, monkeypatch):
    source = tmp_path / 'original.bundle'
    destination = tmp_path / 'material.bundle'
    source.write_bytes(b'original bytes')

    def invalid(*args):
        raise OSError(errno.EINVAL, 'invalid parameter')

    monkeypatch.setattr(reproduce.os, 'link', invalid)
    with pytest.raises(OSError) as raised:
        reproduce.link_or_copy_original(source, destination)
    assert raised.value.errno == errno.EINVAL
    assert source.read_bytes() == b'original bytes'
    assert not destination.exists()


def test_existing_destination_is_never_overwritten_when_link_fails(small_device_stage, monkeypatch):
    work, _, _ = small_device_stage

    def occupied(source, destination):
        destination.write_bytes(b'first writer')
        raise FileExistsError(errno.EEXIST, 'destination exists')

    monkeypatch.setattr(reproduce.os, 'link', occupied)
    with pytest.raises(FileExistsError):
        work.stage_device_payload()
    assert not (work.root / work.args.output).exists()


def make_seed(tmp_path, include_lock=True):
    seed = tmp_path / 'seed'
    seed.mkdir()
    responses = []
    for name in SEED_NAMES:
        data = ('synthetic ' + name).encode()
        (seed / f'{name}.pb').write_bytes(data)
        responses.append({'name': name, 'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()})
    lock = ROOT.parent / 'source/tools/public_demo_config-lock.json'
    manifest = {'schema_version': 1, 'source': 'synthetic_public_demo', 'localSimulation': True,
                'resource_version': reproduce.SNAPSHOT, 'schema_sha256': reproduce.digest(ROOT / 'protocol/descriptor.json'),
                'proto_schema_sha256': reproduce.digest(ROOT / 'protocol/schema.proto'),
                'frozen_lua_modules': sorted(reproduce.read_json(lock)['modules']),
                'responses': responses}
    if include_lock:
        manifest['frozen_lua_lock_sha256'] = reproduce.digest(lock)
    (seed / 'manifest.json').write_bytes(reproduce.encoded_json(manifest))
    return seed


@pytest.mark.parametrize('include_lock', [False, True])
def test_stage_requires_the_public_demo_config_lock(small_device_stage, tmp_path, include_lock):
    work, _, _ = small_device_stage
    work.args.seed_dir = make_seed(tmp_path, include_lock=include_lock)
    if include_lock:
        path = work.args.seed_dir / 'manifest.json'
        manifest = reproduce.read_json(path)
        manifest['frozen_lua_lock_sha256'] = 'a' * 64
        path.write_bytes(reproduce.encoded_json(manifest))
    with pytest.raises(reproduce.ReproductionError, match='frozen Lua configuration lock'):
        work.stage_device_payload()
    assert not (work.root / work.args.output).exists()


def test_verify_rejects_zero_file_composite_without_files_directory(tmp_path):
    payload = tmp_path / 'payload'
    payload.mkdir()
    (payload / 'manifest.json').write_bytes(reproduce.encoded_json(
        {'snapshot': int(reproduce.SNAPSHOT), 'variant': 'baseline', 'files': []}))
    work = reproduce.Work(reproduce.parser().parse_args(['--work', str(tmp_path), 'verify-device-payload']))
    with pytest.raises(reproduce.ReproductionError, match='files directory|empty'):
        work.verify_payload(payload)


@pytest.mark.parametrize('mutation,reason', [
    ('empty', 'empty'),
    ('base', 'official base'),
    ('base-member', 'official base'),
    ('base-count', 'official base'),
    ('stub', 'login stub'),
    ('lua', 'offline Lua'),
    ('lua-index', 'offline Lua'),
    ('source-path', 'Lua source paths'),
    ('source-mode', 'source mode'),
    ('git-revision', 'Git revision'),
    ('apk', 'APK'),
    ('physical', 'physical'),
    ('physical-member', 'physical'),
    ('seed', 'seed'),
    ('seed-member', 'seed'),
    ('seed-none', 'seed'),
])
def test_verify_rejects_self_consistent_but_incomplete_payload(small_device_stage, tmp_path, mutation, reason):
    work, _, _ = small_device_stage
    work.args.seed_dir = make_seed(tmp_path)
    work.stage_device_payload()
    payload = work.root / work.args.output
    path = payload / 'manifest.json'
    manifest = reproduce.read_json(path)
    layers = {'empty': None, 'base': 'official-base', 'base-member': 'official-base', 'stub': 'login-stub',
              'lua': 'offline-lua', 'lua-index': 'offline-lua', 'physical': 'original-physical-lua',
              'physical-member': 'original-physical-lua', 'seed': 'synthetic-seed', 'seed-member': 'synthetic-seed'}
    if mutation in layers:
        removed = [row for row in manifest['files'] if layers[mutation] in (None, row['layer'])]
        if mutation in {'base-member', 'lua-index', 'physical-member', 'seed-member'}:
            name = {'base-member': 'PlayerAssets/playerassets.assets', 'lua-index': 'OfflineArenaModules.lua',
                    'physical-member': 'Physics.lua', 'seed-member': 'EnterGameRsp.pb'}[mutation]
            removed = [row for row in removed if row['path'].endswith(name)]
            assert len(removed) == 1
        for row in removed:
            (payload / 'files' / row['path']).unlink()
            manifest['files'].remove(row)
            manifest['lua_source_paths'].pop(row['path'], None)
        if mutation.startswith('base'):
            base = [row for row in manifest['files'] if row['layer'] in {'official-base', 'login-stub'}]
            manifest.update(device_base_file_count=len(base), device_base_bytes=sum(row['bytes'] for row in base))
    elif mutation == 'base-count':
        manifest.update(device_base_file_count=0, device_base_bytes=0)
    elif mutation == 'source-path':
        manifest['lua_source_paths']['o'] = 'patches/lua/Unrelated.lua'
    elif mutation == 'source-mode':
        manifest.pop('lua_source_mode', None)
    elif mutation == 'git-revision':
        manifest['git_revision'] = '123456'
    elif mutation == 'apk':
        manifest['original_apk_sha256'] = '0' * 64
    elif mutation == 'seed-none':
        manifest['synthetic_seed'] = False
    path.write_bytes(reproduce.encoded_json(manifest))
    with pytest.raises(reproduce.ReproductionError, match=reason):
        work.verify_payload(payload)


def test_verify_reads_published_payload_without_original_work_inputs(small_device_stage, tmp_path):
    work, _, _ = small_device_stage
    work.args.seed_dir = make_seed(tmp_path)
    work.stage_device_payload()
    original = work.root / work.args.output
    copy = tmp_path / 'independent'
    shutil.copytree(original, copy)
    work.root = tmp_path / 'no-resource-tree'
    work.verify_payload(copy)


def test_snapshot_describes_full_world_boss_overlay():
    assert 'overlay' in reproduce.read_json(ROOT.parent / 'SNAPSHOT.json')['world_boss_status']
