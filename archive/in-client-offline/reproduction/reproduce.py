#!/usr/bin/env python3
"""Build an isolated work directory for the frozen Android offline project."""

import argparse
import hashlib
import importlib.metadata
import json
import os
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import NamedTemporaryFile, TemporaryDirectory, mkdtemp
from urllib.error import URLError
from urllib.request import ProxyHandler, Request, build_opener
import xml.etree.ElementTree as ET
from zipfile import ZipFile


HERE = Path(__file__).resolve().parent
ARCHIVE = HERE.parent
SOURCE = ARCHIVE / 'source'
SNAPSHOT = '134405862109014364'
APK_NAME = 'mumu-official-2.0.0-build23.apk'
VARIANTS = {
    'baseline': None,
    'arena-candidate': ARCHIVE / 'candidates/arena-native-lifecycle-overlay',
    'world-boss-wip': ARCHIVE / 'wip/world-boss-overlay',
}
UPDATE_SHA = '455d4e48ac21fccb5aafd338fc4388568d1a997ec807ecd4d4a3e4fd6fd99836'
VERSION_SHA = '41af07ec079ebec86e8b7a26048889b4cbf6289c851bead3aa2b1280edd8d34b'
PROTO_LUA_SHA = '5129771e7176659ae7ccb82625674cda3a9cac06d1135562dd44a099f8da75a4'
STUB_SHA = '1a2d85bac440c0ba4e4dee021480ba24f85866c279bbd352e631773faf9c8f96'
APK_CERT_SHA = '172c81f4945843ef32cec41091b95a8b1d75d02ba8fb67aec912a97a13fea951'
LOCAL_IGNORE = shutil.ignore_patterns(
    '__pycache__', '.pytest_cache', '.pytest-tmp', '.venv', '.local', '.git*',
    'build', 'dist', 'vendor', 'resources', 'profiles', 'archive', 'archives',
    'game-source-134405', 'game-code-134405', 'profile*.json', 'profile-*.txt', '*.p12', '*.keystore',
    '*.apk', '*.bundle', '*.pb', '*.pem', '*.key', '*.so', '*.dll', '*.exe',
)


class ReproductionError(RuntimeError):
    pass


def encoded_json(value):
    return (json.dumps(value, ensure_ascii=False, indent=2) + '\n').encode('utf-8')


def read_json(path):
    return json.loads(path.read_bytes())


def digest(path, algorithm='sha256'):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def require(condition, message):
    if not condition:
        raise ReproductionError(message)


def ignore_local_source(directory, entries):
    ignored = LOCAL_IGNORE(directory, entries)
    for name in set(entries) - ignored:
        path = Path(directory) / name
        require(not path.is_symlink() and not path.is_junction(), f'linked source entry: {path}')
    return ignored


def verified(path, size=None, md5=None, sha256=None):
    require(path.is_file(), f'missing {path}')
    require(size is None or path.stat().st_size == size, f'unexpected size for {path}')
    for algorithm, expected in (('md5', md5), ('sha256', sha256)):
        if expected is not None:
            require(digest(path, algorithm) == expected, f'{algorithm} mismatch for {path}')
    return path


def atomically_write(path, writer):
    path.parent.mkdir(parents=True, exist_ok=True)
    stream = NamedTemporaryFile(dir=path.parent, prefix='.', suffix='.part', delete=False)
    temporary = Path(stream.name)
    try:
        with stream:
            writer(stream)
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def write(path, payload):
    if not path.is_file() or path.read_bytes() != payload:
        atomically_write(path, lambda stream: stream.write(payload))


def read_only_copy(source, destination):
    def copy(stream):
        with source.open('rb') as original:
            shutil.copyfileobj(original, stream, length=4 * 1024 * 1024)

    atomically_write(destination, copy)


def fetch(path, url, sources, *, offline, size=None, md5=None, sha256=None, proxy=False):
    def import_file(stream):
        source = next((candidate for candidate in sources if candidate.is_file()), None)
        if source:
            with verified(source, size, md5, sha256).open('rb') as handle:
                shutil.copyfileobj(handle, stream, length=4 * 1024 * 1024)
            return
        require(not offline, f'{path.name} missing from work/cache with --offline')
        opener = build_opener() if proxy else build_opener(ProxyHandler({}))
        request = Request(url, headers={'User-Agent': 'UnityPlayer/2021.3.45f2c1'})
        try:
            with opener.open(request, timeout=60) as response:
                remaining = size
                while data := response.read(4 * 1024 * 1024):
                    if remaining is not None:
                        remaining -= len(data)
                        require(remaining >= 0, f'download exceeded frozen size for {path.name}')
                    stream.write(data)
        except (URLError, TimeoutError) as error:
            raise ReproductionError(f'download failed for {path.name} ({type(error).__name__})') from None

    if not path.exists():
        def validate_before_publish(stream):
            import_file(stream)
            stream.flush()
            verified(Path(stream.name), size, md5, sha256)

        atomically_write(path, validate_before_publish)
    else:
        verified(path, size, md5, sha256)
    return path


def trusted_inputs():
    specification = read_json(HERE / 'INPUTS.json')
    for row in specification['files']:
        verified(HERE / row['path'], row['bytes'], sha256=row['sha256'])
    return specification


def synthetic_profile():
    card_uid = 800000000000000009
    turns = [
        {'frame': frame * 30, 'sourceUid': card_uid + frame % 6,
         'units': [{'unitUid': card_uid + side, 'hp': 12000 - 10 * frame - side,
                    'effects': {f'@n:{40000102 + effect}': effect * 2 for effect in range(6)}}
                   for side in range(8)]}
        for frame in range(97)
    ]
    return {
        'actor': {'uin': 800000001, 'name': 'Synthetic profile benchmark'},
        'cardList': [
            {'cardUid': card_uid + card, 'uin': 800000001, 'cardId': 10000100 + card,
             'gradeUpSkills': {f'@n:{41012100 + card}': 2, f'@n:{41013100 + card}': 1},
             'ownFashionIds': {f'@n:{12001001 + card}': 1700000000},
             'attributes': {f'@n:{40000100 + column}': 110 * column + card for column in range(26)}}
            for card in range(41)
        ],
        'items': [{"itemId": 21000001 + index, "count": 2 * index} for index in range(58)],
        'badges': [{'badgeId': 30000101 + index, 'progress': index} for index in range(23)],
        'ownFashions': {f'@n:{12001100 + index}': 1700000000 for index in range(42)},
        'finishedGuides': {f'@n:{2000 + index}': True for index in range(17)},
        'prepare': {'@n:10000': {'cardUid2Pos': {f'@n:{card_uid}': 101}}},
        'chapters': {f'@n:{50000100 + index}': {'stars': [3, 2, 1]} for index in range(5)},
        'sceneInfos': [{'sceneType': index, 'currentChapter': 50000100 + index} for index in range(1, 6)],
        'processed_transactions': {f'test-{index}': {'count': index} for index in range(32)},
        'processed_battles': {str(index): {'settled_at': index} for index in range(4)},
        'battleResults': {str(index): {'battleId': index, 'turns': turns} for index in range(5)},
        'battlePrepares': {str(index): {'cardUid2Pos': {f'@n:{card_uid + index}': 101}} for index in range(6)},
        'localMail': {'localSimulation': True, 'mailUid': 9007199254740993},
    }


def cache_paths(args, relative):
    if args.cache is None:
        return ()
    return (args.cache / relative, args.cache / 'resources' / relative)


class Work:
    def __init__(self, args):
        self.args = args
        self.root = args.work.resolve()
        self.snapshot = self.root / 'resources' / SNAPSHOT
        self.input = trusted_inputs()
        self.frozen = read_json(HERE / 'frozen-snapshot.json')
        self.env = dict(os.environ, PYTHONUTF8='1', PYTHONDONTWRITEBYTECODE='1',
                        PYTEST_DISABLE_PLUGIN_AUTOLOAD='1')
        self.env.pop('PYTHONPATH', None)
        self.env.pop('PYTHONHOME', None)
        self.env.pop('PYTEST_ADDOPTS', None)
        self.env.pop('PYTEST_PLUGINS', None)
        self.env.pop('STARFALL_DEMO_CONFIG', None)
        self.bash = None
        self.tools = {}

        require(not self.root.is_relative_to(ARCHIVE) and not ARCHIVE.is_relative_to(self.root),
                'work directory must be separate from the archived sources')
        if args.cache:
            cache = args.cache.resolve()
            require(not cache.is_relative_to(self.root) and not self.root.is_relative_to(cache),
                    'work directory must be separate from the input cache')

    def checked(self, relative):
        path = self.root / relative
        resolved = path.resolve()
        require(resolved.is_relative_to(self.root), f'path escapes work directory: {path} -> {resolved}')
        return path

    def bootstrap(self):
        variant = self.args.variant
        marker = self.checked('.legacy-work.json')
        if marker.exists():
            require(read_json(marker) == {'variant': variant, 'snapshot': SNAPSHOT},
                    'existing work directory was created for another variant or snapshot')
        else:
            require(not self.root.exists() or (self.root.is_dir() and not any(self.root.iterdir())),
                    f'refusing non-empty unowned work directory: {self.root}')
            overlay = VARIANTS[variant]
            if overlay:
                require(overlay.is_dir(), f'missing source overlay {overlay}')
            for directory in (SOURCE, overlay):
                if directory is not None:
                    self.copy_sources(directory)
            for name in ('LICENSE', 'NOTICE'):
                license_file = ARCHIVE.parents[1] / name
                if license_file.is_file():
                    read_only_copy(license_file, self.root / name)
            write(marker, encoded_json({'variant': variant, 'snapshot': SNAPSHOT}))

        for path in ('build', 'resources', 'tools', 'profiles', 'outputs', 'companion/app/src/main/assets'):
            self.checked(path).mkdir(parents=True, exist_ok=True)
        freeze = self.checked(f'resources/{SNAPSHOT}/snapshot.json')
        write(freeze, (HERE / 'frozen-snapshot.json').read_bytes())
        update = encoded_json(self.frozen['update_info']).replace(b'\n', b'\r\n')
        require(hashlib.sha256(update).hexdigest() == UPDATE_SHA, 'frozen updateinfo changed')
        for path in (f'resources/{SNAPSHOT}/updateinfo.json', 'companion/app/src/main/assets/updateinfo.json'):
            write(self.checked(path), update)
        write(self.checked('build/profile.synthetic.json'), json.dumps(
            {'schema_version': 1, 'revision': 1, 'profile': synthetic_profile()},
            separators=(',', ':'), ensure_ascii=False,
        ).encode('utf-8'))
        # Public host-test input. It is deployed only when the operator selects this local simulation.
        mail = {'version': 1, 'title': '本地测试礼物', 'content': '离线开发测试用，非充值',
                'items': [{'itemId': 21000002, 'count': 120}, {'itemId': 21100001, 'count': 10}]}
        local_mail = self.checked('profiles/local-mail.json')
        if not local_mail.exists():
            write(local_mail, encoded_json(mail))
        support = self.checked('build/repro-support')
        shutil.copytree(HERE / 'support', support, dirs_exist_ok=True)
        shutil.copytree(HERE / 'protocol', support / 'protocol', dirs_exist_ok=True)
        shutil.copytree(HERE / 'third_party/unluac', support / 'unluac', dirs_exist_ok=True,
                        ignore=shutil.ignore_patterns('*.jar'))
        for path in (HERE / 'opmap', HERE / 'third_party/unluac/unluac.jar'):
            write(support / path.name, path.read_bytes())
        self.env['STARFALL_REPRO_SUPPORT'] = str(support)
        print(f'Workspace {self.root} ({variant}); frozen updateinfo SHA256 {UPDATE_SHA}', flush=True)

    def copy_sources(self, directory):
        manifest = ARCHIVE / 'SOURCE_MANIFEST.json'
        if self.args.from_checkout or not manifest.is_file():
            shutil.copytree(directory, self.root, dirs_exist_ok=True, ignore=ignore_local_source)
            if (directory / '.gitignore').is_file():
                read_only_copy(directory / '.gitignore', self.root / '.gitignore')
            return
        prefix = directory.relative_to(ARCHIVE).as_posix() + '/'
        rows = [row for row in read_json(manifest)['files'] if row['path'].startswith(prefix)]
        require(rows, f'public source manifest has no files for {prefix}')
        for row in rows:
            relative = row['path'].removeprefix(prefix)
            source = directory / relative
            require(source.resolve().is_relative_to(directory), f'unsafe public source path: {row["path"]}')
            verified(source, row['bytes'], sha256=row['sha256'])
            read_only_copy(source, self.checked(relative))

    def run(self, *command, capture=False, **kwargs):
        if capture:
            kwargs['stderr'] = subprocess.STDOUT
        return subprocess.run(list(map(str, command)), cwd=self.root, env=self.env,
                              check=True, stdout=subprocess.PIPE if capture else None, **kwargs).stdout

    def py(self, *command, **kwargs):
        return self.run(sys.executable, '-X', 'utf8', '-B', *command, **kwargs)

    def mirror_metadata(self):
        from tools.resource_mirror import BundleInfo, read_catalog_bytes

        args = self.args
        url = self.frozen['download_url']

        def get(local, remote, **hashes):
            sources = cache_paths(args, Path(SNAPSHOT) / local)
            if args.cache:
                sources += (args.cache / local,)
            return fetch(self.checked(Path('resources') / SNAPSHOT / local), f'{url}/{remote}',
                         sources, offline=args.offline, **hashes)

        info = self.frozen['update_info']
        version = get('versions-cdn.json', self.frozen['version_file'], size=info['size'],
                      md5=info['hash'], sha256=VERSION_SHA)
        version_data = read_json(version)
        require(version_data == self.frozen['version_data'], 'CDN version index differs from frozen index')
        read_only_copy(version, self.checked(f'resources/{SNAPSHOT}/versions.json'))
        rows = ()
        for item in version_data['data']:
            name = item['name']
            catalog = get(f'catalogs/{name}.json', self.frozen['catalog_remote_names'][name],
                          size=item['size'], md5=item['hash'])
            rows += read_catalog_bytes(catalog.read_bytes(), name).bundles
        expected = tuple(BundleInfo(row['category'], row['name'], row['hash'], row['size'], tuple(row['deps']))
                         for row in self.frozen['bundles'])
        require(rows == expected, 'CDN catalog rows differ from frozen index')
        return rows

    def mirror_bundles(self, rows):
        args = self.args
        items = {item.hash: item for item in rows}
        bundles = self.checked(Path('resources') / SNAPSHOT / 'bundles')
        bundles.mkdir(exist_ok=True)

        def get(item):
            path = Path('bundles') / (item.hash + '.bundle')
            sources = cache_paths(args, Path(SNAPSHOT) / path)
            if args.cache:
                sources += (args.cache / path,)
            # Resolve the parent before launching worker threads. The leaves are validated basenames.
            require(not (bundles / path.name).is_symlink(), f'linked bundle path: {path.name}')
            return fetch(bundles / path.name,
                         f'{self.frozen["download_url"]}/{path.name}', sources,
                         offline=args.offline, size=item.size, md5=item.hash)

        with ThreadPoolExecutor(max_workers=args.workers) as pool:
            for count, _ in enumerate(pool.map(get, items.values()), 1):
                if count % 1000 == 0 or count == len(items):
                    print(f'Bundle hashes verified: {count}/{len(items)}', flush=True)

    def apk(self):
        args = self.args
        row = self.input['apk']
        local = Path('clients') / APK_NAME
        sources = cache_paths(args, local)
        if args.apk:
            sources = (args.apk.resolve(strict=True), *sources)
        require(args.apk is None or sources[0].is_file(), '--apk must reference an APK file')
        return fetch(self.checked(Path('resources') / local), row['url'], sources,
                     offline=args.offline, size=row['bytes'], md5=row['md5'], sha256=row['sha256'])

    def extract_player_assets(self, apk):
        from tools.android_resources import extract_player_assets

        output = self.checked('resources/clients/mumu-official-2.0.0-build23')
        extract_player_assets(apk, self.input['apk']['md5'], output)
        return output

    def windows_tools(self, *, lua=False, bridge=False, llvm=False):
        args = self.args
        require(os.name == 'nt' and sys.maxsize > 2**32, 'this workflow requires Windows x64')

        def executable(override, *candidates):
            if override:
                return Path(override).resolve(strict=True)
            for candidate in candidates:
                found = shutil.which(str(candidate), path=self.env['PATH'])
                if found:
                    return Path(found).resolve(strict=True)
            raise ReproductionError(f'missing executable ({", ".join(map(str, candidates))})')

        if args.jdk:
            self.env['PATH'] = str(args.jdk.resolve(strict=True) / 'bin') + os.pathsep + self.env['PATH']
        if lua:
            for key, override in (('LUA54', args.lua), ('LUAC54', args.luac)):
                self.env[key] = str(executable(override or os.environ.get(key), key.lower(), key[:-2].lower()))
                version = self.run(self.env[key], '-v', capture=True)
                require(b'Lua 5.4.8' in version, f'{key} must report Lua 5.4.8')
        for key in ('java', 'javac', 'jar', 'keytool') if bridge else ('java',):
            tool = executable(None, key)
            if args.jdk:
                require(tool.parent == args.jdk.resolve() / 'bin', f'missing {key} from --jdk')
            self.tools[key] = tool
        java = self.run(self.tools['java'], '-version', capture=True)
        require(b'"17.0.18' in java, 'Java must report JDK 17.0.18')
        if bridge:
            require(b'17.0.18' in self.run(self.tools['javac'], '-version', capture=True),
                    'javac must report 17.0.18')
            self.bash = executable(args.git_bash or os.environ.get('GIT_BASH'),
                                   Path(os.environ.get('ProgramFiles', 'C:/Program Files')) / 'Git/bin/bash.exe')
            system = self.run(self.bash, '-c', 'uname -s && command -v cygpath && command -v unzip', capture=True)
            require(b'MINGW' in system or b'MSYS' in system, 'choose Git for Windows Bash using --git-bash')
            self.env['GIT_BASH'] = str(self.bash)
        if llvm:
            directory = args.llvm_bin or os.environ.get('STARFALL_LLVM_BIN')
            require(directory is not None, 'provide llvm-mingw 20261020 with --llvm-bin or STARFALL_LLVM_BIN')
            directory = Path(directory).resolve(strict=True)
            for filename in ('clang.exe', 'llvm-readobj.exe'):
                version = self.run(directory / filename, '--version', capture=True)
                require(b'version 23.1.4' in version, f'{filename} must report LLVM 23.1.4')
            self.env['STARFALL_LLVM_BIN'] = str(directory)

    def python_tools(self):
        require(sys.version_info[:3] == (3, 13, 5), 'use Python 3.13.5 for the frozen workflow')
        for line in (HERE / 'requirements.lock').read_text(encoding='utf-8').splitlines():
            if '==' not in line:
                continue
            name, expected = line.split()[0].split('==', 1)
            try:
                current = importlib.metadata.version(name)
            except importlib.metadata.PackageNotFoundError:
                current = 'not installed'
            require(current == expected,
                    f'{name} is {current}; install requirements.lock (expected {expected})')

    def prepare_modules(self):
        from tools.arena_runtime_assets import export_native_assets
        from tools.original_lua_bundle import ORIGINAL_BUNDLE_MD5

        normalized = self.checked('outputs/game-code-134405')
        game_source = self.checked('outputs/game-source-134405')
        support = self.checked('build/repro-support')
        for name in (ORIGINAL_BUNDLE_MD5, '904ee34c766c4bfeb496b9ebe55a1571'):
            self.py('-m', 'tools.extract_lua_bundle', self.snapshot / 'bundles' / (name + '.bundle'), normalized)
        require(len(list(normalized.glob('*.lua'))) == 14600, 'unexpected normalized Lua count')
        report = self.checked('build/repro-unluac.tsv')
        self.run(self.tools['java'], '--class-path', support / 'unluac.jar', HERE / 'BatchDecompile.java',
                 normalized, game_source, support / 'opmap', report)
        missing = sorted(path.name for path in normalized.glob('*.lua') if not (game_source / path.name).is_file())
        failure_names = sorted(line.split('\t')[0] for line in report.read_text(encoding='utf-8').splitlines())
        require(len(list(game_source.glob('*.lua'))) == 14560 and len(missing) == 40
                and missing == failure_names and all(name.endswith('ByName.lua') for name in missing),
                f'unexpected Lua decompilation coverage; inspect {report}')
        verified(game_source / 'Proto.lua', sha256=PROTO_LUA_SHA)
        native, native_manifest = export_native_assets(self.snapshot, self.checked('build/arena-assets'))
        require((native_manifest['moduleCount'], native_manifest['nativeBytesTotal']) == (341, 19438731),
                'unexpected physical Lua count or size')

        protocol = self.checked('build/repro-protocol')
        protocol.mkdir(exist_ok=True)
        tool = (self.tools['java'], '-jar', support / 'unluac.jar')
        instructions = self.run(*tool, '--disassemble', '--opmap', support / 'opmap', normalized / 'Proto.lua',
                                capture=True)
        standard = b'\n'.join(line for line in instructions.splitlines() if not line.startswith((b'.op\t', b'.op ')))
        write(protocol / 'Proto.asm', standard + b'\n')
        self.run(*tool, '--assemble', '--output', protocol / 'Proto.lua', protocol / 'Proto.asm')
        self.run(self.env['LUA54'], support / 'extract_protocol.lua', protocol, protocol)
        for made, expected in (('original.Proto.Schema.proto', 'schema.proto'),
                               ('original.FileDescriptorProto.json', 'descriptor.json')):
            verified(protocol / made, sha256=digest(HERE / 'protocol' / expected))
        print(f'Original Lua ready: 14600 normalized, 14560 decompiled, 40 ByName failures in {report}')
        print(f'Physical modules: {native_manifest["moduleCount"]} in {native}; protocol matches the frozen schema')

    def sdk_and_cert(self):
        for name, row in read_json(self.root / 'tools/vendor-manifest.json').items():
            if not name.startswith('android_sdk_'):
                continue
            destination = self.checked(row['archive'])
            sources = (self.args.sdk_cache / destination.name,) if self.args.sdk_cache else ()
            fetch(destination, row['url'], sources, offline=self.args.offline, size=row['size'],
                  sha256=row['sha256'], proxy=True)
        self.check_removal_targets('tools/vendor/android-sdk/.extract-tmp',
                                   'tools/vendor/android-sdk/build-tools/35.0.0',
                                   'tools/vendor/android-sdk/platforms/android-35')
        self.run(self.bash, 'tools/fetch-android-sdk.sh')
        self.checked('companion/app/src/main/assets/bridge_tls.p12')
        self.checked('tools/vendor/keystore/bridge.keystore')
        self.run(self.bash, 'tools/make-bridge-cert.sh')

    def check_removal_targets(self, *paths):
        for relative in paths:
            target = self.checked(relative)
            require(not target.is_symlink() and not target.is_junction(), f'linked build target: {target}')
            if target.is_dir():
                for parent, dirs, _ in target.walk(follow_symlinks=False):
                    for name in dirs:
                        path = parent / name
                        require(not path.is_symlink() and not path.is_junction(), f'linked build directory: {path}')

    def prepare(self):
        self.python_tools()
        rows = self.mirror_metadata()
        if self.args.only == 'modules':
            self.windows_tools(lua=True)
            self.mirror_bundles(row for row in rows if row.name in {'assets_lualogic.bundle', 'assets_luaconfig.bundle'})
            self.prepare_modules()
            return
        self.windows_tools(lua=True, bridge=True, llvm=True)
        self.mirror_bundles(rows)
        apk = self.apk()
        self.extract_player_assets(apk)
        library = self.checked('build/control/decoded/lib/arm64-v8a/libil2cpp.so')
        from tools.offline_runtime import validate_original_library

        def extract(stream):
            with ZipFile(apk) as archive, archive.open('lib/arm64-v8a/libil2cpp.so') as original:
                shutil.copyfileobj(original, stream)

        if not library.is_file():
            atomically_write(library, extract)
        validate_original_library(library)
        self.sdk_and_cert()
        self.prepare_modules()
        write(self.checked('build/repro-prepared.json'), encoded_json({
            'snapshot': int(SNAPSHOT), 'bundles': len(rows), 'apkSha256': self.input['apk']['sha256'],
            'variant': self.args.variant,
        }))

    def test_host(self):
        self.python_tools()
        self.windows_tools(lua=True, bridge=True, llvm=True)
        require(self.checked('build/repro-prepared.json').is_file(), 'run full prepare before test-host')
        self.check_removal_targets('companion/tests/build')
        run = Path(mkdtemp(prefix='host-tests-', dir=self.checked('build')))
        report = run / 'results.xml'
        try:
            self.py('-m', 'pytest', '-q', '-rs', '--tb=short', '-p', 'no:cacheprovider',
                    '--basetemp', run / 'tmp', '--junitxml', report, 'tests')
        finally:
            print(f'Host test report: {report}')
        skips = ET.parse(report).findall('.//skipped')
        require(not skips, f'{len(skips)} skipped tests; the full host suite requires every test to execute')

    def build_bridge(self):
        self.windows_tools(bridge=True)
        self.sdk_and_cert()
        self.check_removal_targets('companion/build')
        self.run(self.bash, 'tools/build-companion.sh')
        apk = self.checked('companion/build/dev.fallstar.offline.bridge.apk')
        with ZipFile(apk) as archive:
            require(hashlib.sha256(archive.read('assets/updateinfo.json')).hexdigest() == UPDATE_SHA,
                    'companion APK contains different updateinfo bytes')
            key = self.checked('companion/app/src/main/assets/bridge_tls.p12').read_bytes()
            require(archive.read('assets/bridge_tls.p12') == key, 'companion APK contains different TLS bytes')

    def release_sources(self):
        git_root = ARCHIVE.parents[1]
        if self.args.working_source:
            root = self.checked('patches')
            files = [root / 'offline.lua', *sorted((root / 'lua').glob('*.lua'))]
            return None, {p.relative_to(self.root).as_posix(): p.read_bytes() for p in files}

        def git(*args):
            return self.run('git', '-C', git_root, *args, capture=True)

        requested = self.args.revision
        require(requested is None or re.fullmatch(r'[0-9a-f]{40}', requested), '--revision requires a full Git SHA')
        revision = git('rev-parse', '--verify', f'{requested or "HEAD"}^{{commit}}').decode().strip()
        files = {}
        for root in (SOURCE, VARIANTS[self.args.variant]):
            if root is None:
                continue
            prefix = root.relative_to(git_root).as_posix() + '/'
            listing = git('ls-tree', '-r', '--name-only', revision, '--', prefix + 'patches').decode()
            require(listing.strip(), f'no archive patch source at {revision}:{prefix}patches')
            for path in listing.splitlines():
                name = path.removeprefix(prefix)
                if re.fullmatch(r'patches/(?:offline\.lua|lua/[A-Za-z_][A-Za-z0-9_]*\.lua)', name):
                    files[name] = git('show', f'{revision}:{path}')
        return revision, files

    def stage_device_payload(self):
        from tools.android_resources import stage, verify_staging
        from tools.arena_runtime_assets import export_native_assets
        from tools.original_lua_bundle import ORIGINAL_BUNDLE_MD5

        require(self.checked('build/repro-prepared.json').is_file(), 'run full prepare before staging')
        output = self.checked(self.args.output)
        require(not output.exists(), f'{output} exists; choose a new stage destination using --output')
        self.windows_tools(bridge=True)
        self.sdk_and_cert()
        apk = self.apk()
        certificate = self.run(
            self.tools['java'], '-jar', self.checked('tools/vendor/android-sdk/build-tools/35.0.0/lib/apksigner.jar'),
            'verify', '--print-certs', apk, capture=True,
        )
        require(APK_CERT_SHA.encode('ascii') in certificate.lower(), 'official APK signer differs from the frozen client')
        print(f'Official APK signer verified: {APK_CERT_SHA}', flush=True)
        assets = self.extract_player_assets(apk)
        base = self.checked('build/device-base')
        base_manifest = stage(self.snapshot, assets, base)
        checked = verify_staging(base, full=True)
        require(checked['ok'], 'device base stage did not match the frozen manifest')
        revision, files = self.release_sources()

        stub_name = ORIGINAL_BUNDLE_MD5 + '.bundle'
        stub = self.checked(Path('build/override') / stub_name)
        stub.parent.mkdir(exist_ok=True)
        if not (stub.is_file() and stub.stat().st_size == 7897630 and digest(stub) == STUB_SHA):
            with TemporaryDirectory(prefix='login-stub-', dir=stub.parent) as temporary:
                candidate = Path(temporary) / stub_name
                self.py('-m', 'tools.original_lua_bundle', 'patch', '--input', self.snapshot / 'bundles' / stub_name,
                        '--output', candidate)
                verified(candidate, size=7897630, sha256=STUB_SHA)
                os.replace(candidate, stub)
        native, _ = export_native_assets(self.snapshot, self.checked('build/arena-assets'))

        output.parent.mkdir(parents=True, exist_ok=True)
        draft = Path(mkdtemp(prefix='device-payload-', dir=output.parent))
        entries = []

        def add(relative, path, layer):
            destination = draft / 'files' / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            if layer == 'official-base' and destination.suffix != '.json':
                os.link(path, destination)
            else:
                read_only_copy(path, destination)
            entries.append({'path': relative, 'bytes': destination.stat().st_size,
                            'sha256': digest(destination), 'layer': layer})

        overlay = 'Bundles/' + stub_name
        for row in base_manifest['files']:
            relative = row['path']
            if relative == overlay:
                add(relative, stub, 'login-stub')
            else:
                add(relative, base / relative, 'official-base')
        require(sum(row['layer'] == 'login-stub' for row in entries) == 1,
                'staged base does not include the loose official logic bundle')
        require('patches/offline.lua' in files, 'missing archived offline bootstrap')
        source_paths = {}
        for relative, payload in sorted(files.items()):
            if relative.endswith('/LoginScriptList.lua'):
                continue
            target = 'o' if relative == 'patches/offline.lua' else 'StarfallOffline/lua/' + Path(relative).name
            destination = draft / 'files' / target
            write(destination, payload)
            entries.append({'path': target, 'bytes': len(payload), 'sha256': hashlib.sha256(payload).hexdigest(),
                            'layer': 'offline-lua'})
            source_paths[target] = relative
        for path in sorted(native.iterdir()):
            add(f'StarfallOffline/arena-assets/{SNAPSHOT}/{path.name}', path, 'original-physical-lua')
        if self.args.seed_dir:
            seed = self.args.seed_dir.resolve(strict=True)
            expected = {'EnterGameRsp', 'GetSceneInfoRsp', 'GetSceneInfoHomeRsp', 'GetChapterStageRsp',
                        'GetAllCardsRsp', 'GetItemsRsp', 'GetCardAllTeamRsp'}
            manifest = read_json(seed / 'manifest.json')
            responses = manifest['responses']
            require(manifest['source'] == 'synthetic_public_demo' and manifest['localSimulation'] is True
                    and int(manifest['resource_version']) == int(SNAPSHOT)
                    and manifest['schema_sha256'] == digest(HERE / 'protocol/descriptor.json')
                    and len(responses) == len(expected) and {row['name'] for row in responses} == expected,
                    'seed directory must contain the seven verified frozen synthetic public demo responses')
            require({path.name for path in seed.iterdir()} == {'manifest.json', *(name + '.pb' for name in expected)},
                    'unexpected files in synthetic seed directory')
            for row in responses:
                name = row['name'] + '.pb'
                path = verified(seed / name, row['bytes'], sha256=row['sha256'])
                add('StarfallOffline/archive/' + name, path, 'synthetic-seed')
            add('StarfallOffline/archive/manifest.json', seed / 'manifest.json', 'synthetic-seed')
        write(draft / 'manifest.json', encoded_json({
            'snapshot': int(SNAPSHOT), 'variant': self.args.variant, 'git_revision': revision,
            'lua_source_paths': source_paths, 'original_apk_sha256': self.input['apk']['sha256'],
            'original_apk_signer_sha256': APK_CERT_SHA,
            'device_base_file_count': len(base_manifest['files']),
            'device_base_bytes': sum(row['size'] for row in base_manifest['files']),
            'files': entries,
        }))
        self.verify_payload(draft)
        os.rename(draft, output)
        print(f'Device payload: {output}, {len(entries)} verified files, Git revision {revision or "working copy"}')

    def verify_payload(self, path):
        seen = set()
        manifest = read_json(path / 'manifest.json')
        require(manifest['snapshot'] == int(SNAPSHOT) and manifest['variant'] == self.args.variant,
                'device manifest snapshot or variant mismatch')
        for row in manifest['files']:
            relative = Path(row['path'])
            require(not relative.is_absolute() and not relative.drive and '..' not in relative.parts
                    and relative not in seen, f'unsafe or duplicate device manifest path: {relative}')
            target = path / 'files' / relative
            require(target.resolve().is_relative_to(path / 'files') and not target.is_symlink(),
                    f'linked device path: {relative}')
            verified(target, row['bytes'], sha256=row['sha256'])
            seen.add(relative)
        actual = {item.relative_to(path / 'files') for item in (path / 'files').rglob('*') if item.is_file()}
        require(actual == seen, 'device files differ from the composite manifest')
        print(f'Device hashes verified: {len(seen)}')

    def verify_device_payload(self):
        self.verify_payload(self.checked(self.args.output))

    def import_existing_archive(self):
        from tools.account_archive import verify_archive
        from tools.archive_seed import export_seed

        args = self.args
        original = args.archive.resolve(strict=True)
        output = self.checked(args.output)
        require(not output.exists(), f'archive destination already exists: {output}')
        options = {}
        for name in ('home_archive', 'chapter_archive', 'extended_archive', 'shop_archive'):
            source = getattr(args, name)
            if source is not None:
                options[name] = source.resolve(strict=True)
        for source in dict.fromkeys((original, *options.values())):
            require(not output.is_relative_to(source), 'archive output is inside an input directory')

            def capture_path(name):
                relative = Path(name)
                path = (source / relative).resolve()
                require(not relative.is_absolute() and not relative.drive and '..' not in relative.parts
                        and path.is_relative_to(source), f'unsafe capture path: {relative}')
                return path

            manifest = read_json(capture_path('manifest.json'))
            require(str(manifest.get('resource_version')) == SNAPSHOT, 'capture differs from frozen resource version')
            capture_path('coverage.json')
            for entry in manifest.get('responses', []):
                for kind in ('body', 'message'):
                    name = entry.get(f'{kind}_file')
                    require(isinstance(name, str) and name, f'capture lacks a {kind} file name')
                    capture_path(name)
            report = verify_archive(source)
            require(report['verified'] == report['total'],
                    f'capture file verification failed: {report["invalid"]} invalid, {report["missing"]} missing')
        print(encoded_json(export_seed(original, output, **options)).decode('utf-8'), end='')


def parser():
    command = argparse.ArgumentParser(description=__doc__)
    command.add_argument('--work', required=True, type=Path, help='new or previously prepared work directory')
    command.add_argument('--variant', choices=VARIANTS, default='baseline')
    command.add_argument('--from-checkout', action='store_true',
                         help='materialize source edits in this checkout, with local inputs excluded')
    command.add_argument('--cache', type=Path, help='read-only old resources root or frozen snapshot directory')
    command.add_argument('--apk', type=Path, help='read-only local official APK, checked by MD5 and SHA256')
    command.add_argument('--sdk-cache', type=Path, help='directory containing original Google SDK ZIPs')
    command.add_argument('--jdk', type=Path, help='JDK 17.0.18 installation directory')
    command.add_argument('--lua', type=Path, help='Lua 5.4.8 executable (or LUA54)')
    command.add_argument('--luac', type=Path, help='luac 5.4.8 executable (or LUAC54)')
    command.add_argument('--llvm-bin', type=Path, help='llvm-mingw bin directory (or STARFALL_LLVM_BIN)')
    command.add_argument('--git-bash', type=Path, help='Git for Windows Bash executable (or GIT_BASH)')
    sub = command.add_subparsers(dest='action', required=True)
    sub.add_parser('bootstrap', help='materialize sources, frozen literals, and synthetic inputs')
    prepare = sub.add_parser('prepare', help='verify/import resources and rebuild original Lua and tools')
    prepare.add_argument('--only', choices=['modules'], help='prepare Lua and protocol without APK or SDK')
    prepare.add_argument('--offline', action='store_true', help='require local files for every frozen input')
    prepare.add_argument('--workers', type=int, choices=range(1, 9), default=4)
    sub.add_parser('test-host', help='run the entire standard suite and reject skipped tests')
    bridge = sub.add_parser('build-bridge', help='generate local keys and build and verify the companion APK')
    bridge.add_argument('--offline', action='store_true', help='require local SDK archives')
    stage = sub.add_parser('stage-device-payload', help='prepare a verified host directory for manual transfer')
    stage.add_argument('--offline', action='store_true', help='require local frozen APK and SDK archives')
    source = stage.add_mutually_exclusive_group()
    source.add_argument('--revision', help='full SHA of archived source (default: archive checkout HEAD)')
    source.add_argument('--working-source', action='store_true', help='explicitly package this work directory’s patches')
    stage.add_argument('--seed-dir', type=Path, help='optional synthetic public demo directory')
    stage.add_argument('--output', type=Path, default=Path('build/device-payload'),
                       help='new device payload directory inside this work root')
    verify = sub.add_parser('verify-device-payload', help='verify the host directory against the composite manifest')
    verify.add_argument('--output', type=Path, default=Path('build/device-payload'),
                        help='device payload directory inside this work root')
    archive = sub.add_parser('import-existing-archive', help='verify and export a user-supplied capture locally')
    archive.add_argument('--archive', required=True, type=Path)
    archive.add_argument('--output', required=True, type=Path, help='new directory inside this work root')
    for name in ('home', 'chapter', 'extended', 'shop'):
        archive.add_argument(f'--{name}-archive', type=Path)
    return command


def main():
    args = parser().parse_args()
    try:
        work = Work(args)
        work.bootstrap()
        if args.action != 'bootstrap':
            sys.path.insert(0, str(work.root))
            getattr(work, args.action.replace('-', '_'))()
    except (ReproductionError, OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as error:
        print(f'reproduce: {error}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
