#!/usr/bin/env python3
"""Build an isolated work directory for the frozen Android offline project."""

import argparse
import errno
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
DEMO_CONFIG_LOCK_SHA = 'd707e1f11096af82297bc1e5e137a743ef5a3ef8aa496d4202baa95c0198a6cb'
# ZIP members below assets/PlayerAssets/ in the fixed official APK.
APK_PLAYER_ASSETS = {
    '3dbef1b1630fc4e12ba9125f0df4b6a1.bundle': (60717392, '3dbef1b1630fc4e12ba9125f0df4b6a1'),
    '3fdeb5c6f723a09b32e430d76759e7b4.bundle': (60807890, '3fdeb5c6f723a09b32e430d76759e7b4'),
    '8db98d3a2cd0c4364d42c244fcea3c91.bundle': (10937763, '8db98d3a2cd0c4364d42c244fcea3c91'),
    'a4468e7ae1a486b77c40352bb82589af.bundle': (11862413, 'a4468e7ae1a486b77c40352bb82589af'),
    'arts_0c4ea086c07b44bf0764f6fb56621e11.json': (749801, '0c4ea086c07b44bf0764f6fb56621e11'),
    'data_c2bf96f96aefeb2755719dc91b2988d7.json': (98408, 'c2bf96f96aefeb2755719dc91b2988d7'),
    'other_8cd4dbf9692a0bda30cba3337dd5e788.json': (68511, '8cd4dbf9692a0bda30cba3337dd5e788'),
    'playerassets.assets': (1442004298, '219c71558314e67810090cdd181bf5ed'),
    'playerassets.json': (792987, '05995251f2515f8a6e5cebd0fdaec1cf'),
    'versions.json': (363, 'fc15c41784baee2d0127d8ee02825e0e'),
    'video_9b5a51f99d4d57882009f6ac33f2c11e.json': (2744, '9b5a51f99d4d57882009f6ac33f2c11e'),
}
ARENA_INDEX = 'patches/lua/OfflineArenaModules.lua'
LUA_SOURCE_PATH = re.compile(r'patches/(?:offline\.lua|lua/[A-Za-z_][A-Za-z0-9_]*\.lua)')
SEED_RESPONSES = frozenset({
    'EnterGameRsp', 'GetSceneInfoRsp', 'GetSceneInfoHomeRsp', 'GetChapterStageRsp',
    'GetAllCardsRsp', 'GetItemsRsp', 'GetCardAllTeamRsp',
})
SEED_FILES = frozenset({'manifest.json', *(f'{name}.pb' for name in SEED_RESPONSES)})
PHYSICAL_DIR = f'StarfallOffline/arena-assets/{SNAPSHOT}'
SEED_DIR = 'StarfallOffline/archive'
RESERVED_BUILD = {'arena-assets', 'control', 'device-base', 'override', 'demo', 'private-import',
                  'profile.synthetic.json'}
RESERVED_BUILD_PREFIXES = ('repro-', 'host-tests-', '.device-stage-')
SDK_REMOVALS = ('tools/vendor/android-sdk/.extract-tmp',
                'tools/vendor/android-sdk/build-tools/35.0.0',
                'tools/vendor/android-sdk/platforms/android-35')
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


def linked(path):
    return path.is_symlink() or path.is_junction()


def overlap(path, other):
    return path.is_relative_to(other) or other.is_relative_to(path)


def is_sha256(value):
    return isinstance(value, str) and re.fullmatch(r'[0-9a-f]{64}', value) is not None


def ignore_local_source(directory, entries):
    ignored = LOCAL_IGNORE(directory, entries)
    for name in set(entries) - ignored:
        path = Path(directory) / name
        require(not path.is_symlink() and not path.is_junction(), f'linked source entry: {path}')
    return ignored


def verified(path, size=None, md5=None, sha256=None):
    require(path.is_file(), f'missing {path}')
    require(size is None or path.stat().st_size == size, f'unexpected size for {path}')
    hashes = {algorithm: expected for algorithm, expected in (('md5', md5), ('sha256', sha256))
              if expected is not None}
    if len(hashes) == 2:
        results = {algorithm: hashlib.new(algorithm) for algorithm in hashes}
        with path.open('rb') as stream:
            while data := stream.read(4 * 1024 * 1024):
                for result in results.values():
                    result.update(data)
        for algorithm, result in results.items():
            require(result.hexdigest() == hashes[algorithm], f'{algorithm} mismatch for {path}')
    else:
        for algorithm, expected in hashes.items():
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


def link_or_copy_original(source, destination):
    try:
        os.link(source, destination)
    except OSError as error:
        unsupported = {errno.EXDEV, errno.EPERM, errno.EACCES, errno.ENOTSUP, errno.ENOSYS}
        # ERROR_INVALID_FUNCTION and ERROR_NOT_SUPPORTED both map to EINVAL on Windows.
        if error.errno not in unsupported and getattr(error, 'winerror', None) not in {1, 50}:
            raise
        # A destination that appeared while staging must remain intact.
        with source.open('rb') as original, destination.open('xb') as copy:
            shutil.copyfileobj(original, copy, length=4 * 1024 * 1024)


def lua_target(relative):
    if relative == 'patches/offline.lua':
        return 'o'
    return 'StarfallOffline/lua/' + relative.rsplit('/', 1)[-1]


def seed_inventory(seed):
    error = 'seed directory must contain the seven verified frozen synthetic public demo responses'
    require(seed.is_dir() and not linked(seed), error)
    require({path.name for path in seed.iterdir()} == SEED_FILES and
            all(path.is_file() and not linked(path) for path in seed.iterdir()), error)
    manifest = read_json(seed / 'manifest.json')
    require(isinstance(manifest, dict), error)
    lock = verified(SOURCE / 'tools/public_demo_config-lock.json', sha256=DEMO_CONFIG_LOCK_SHA)
    require(manifest.get('frozen_lua_lock_sha256') == DEMO_CONFIG_LOCK_SHA,
            'seed manifest does not match the frozen Lua configuration lock')
    responses = manifest.get('responses')
    require(manifest.get('source') == 'synthetic_public_demo' and manifest.get('localSimulation') is True
            and type(manifest.get('schema_version')) is int and manifest['schema_version'] == 1
            and str(manifest.get('resource_version')) == SNAPSHOT
            and manifest.get('schema_sha256') == digest(HERE / 'protocol/descriptor.json')
            and manifest.get('proto_schema_sha256') == digest(HERE / 'protocol/schema.proto')
            and manifest.get('frozen_lua_modules') == sorted(read_json(lock)['modules'])
            and isinstance(responses, list) and len(responses) == len(SEED_RESPONSES)
            and all(isinstance(row, dict) and isinstance(row.get('name'), str)
                    and type(row.get('bytes')) is int and row['bytes'] > 0 and is_sha256(row.get('sha256'))
                    for row in responses)
            and {row['name'] for row in responses} == SEED_RESPONSES, error)
    return {f'{row["name"]}.pb': (row['bytes'], row['sha256']) for row in responses}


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
        for name in ('cache', 'apk', 'sdk_cache', 'jdk', 'lua', 'luac', 'llvm_bin', 'git_bash'):
            if supplied := getattr(args, name):
                self.separate_input(supplied.resolve(), '--' + name.replace('_', '-'))

    def separate_input(self, supplied, name):
        require(not overlap(supplied, self.root), f'{name} must be separate from the work directory: {supplied}')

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
        if self.args.from_checkout:
            shutil.copytree(directory, self.root, dirs_exist_ok=True, ignore=ignore_local_source)
            if (directory / '.gitignore').is_file():
                read_only_copy(directory / '.gitignore', self.root / '.gitignore')
            return
        require(manifest.is_file(), f'missing {manifest}; use --from-checkout for a development workspace')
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
                tool = Path(override).resolve(strict=True)
                self.separate_input(tool, candidates[0] if candidates else 'Git Bash')
                return tool
            for candidate in candidates:
                found = shutil.which(str(candidate), path=self.env['PATH'])
                if found:
                    tool = Path(found).resolve(strict=True)
                    self.separate_input(tool, str(candidate))
                    return tool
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
            self.separate_input(directory, 'LLVM')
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
        self.check_removal_targets(*SDK_REMOVALS)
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
        if not self.args.working_source:
            return self.git_sources(self.args.revision)
        root = self.checked('patches')
        files = [root / 'offline.lua', *sorted((root / 'lua').glob('*.lua'))]
        sources = {}
        for path in files:
            relative = path.relative_to(self.root).as_posix()
            require(LUA_SOURCE_PATH.fullmatch(relative) and self.checked(relative).is_file()
                    and not linked(path), f'invalid working Lua source: {relative}')
            sources[relative] = path.read_bytes()
        return None, sources

    def git_sources(self, requested):
        git_root = ARCHIVE.parents[1]

        def git(*args):
            return subprocess.check_output(['git', '-C', str(git_root), *args], env=self.env,
                                           stderr=subprocess.STDOUT)

        require(requested is None or re.fullmatch(r'[0-9a-f]{40}', requested),
                '--revision requires a full Git SHA')
        try:
            revision = git('rev-parse', '--verify', f'{requested or "HEAD"}^{{commit}}').decode().strip()
        except subprocess.CalledProcessError as error:
            raise ReproductionError(f'Git revision unavailable in the archive checkout: {requested or "HEAD"}') from error
        files = {}
        for root in (SOURCE, VARIANTS[self.args.variant]):
            if root is None:
                continue
            prefix = root.relative_to(git_root).as_posix() + '/'
            listing = git('ls-tree', '-r', '--name-only', revision, '--', prefix + 'patches').decode()
            require(listing.strip(), f'no archive patch source at {revision}:{prefix}patches')
            for path in listing.splitlines():
                name = path.removeprefix(prefix)
                if LUA_SOURCE_PATH.fullmatch(name):
                    files[name] = git('show', f'{revision}:{path}')
        return revision, files

    def build_destination(self, *, payload):
        output = self.root / self.args.output
        build = self.root / 'build'
        parts = output.relative_to(build).parts if output.is_relative_to(build) else ()
        require(parts and all(part not in {'.', '..'} and not os.path.isreserved(part) for part in parts)
                and output.resolve() == output and not linked(build),
                '--output must be inside the work build directory without linked paths')
        name = parts[0].lower()
        reserved = RESERVED_BUILD if payload else RESERVED_BUILD - {'private-import'} | {'device-payload'}
        require((not payload or len(parts) == 1)
                and name not in reserved and not name.startswith(RESERVED_BUILD_PREFIXES),
                '--output must be a new unreserved build destination; device material must be a direct child')
        for parent in output.parents:
            if not parent.is_relative_to(build):
                break
            require(not linked(parent) and not os.path.lexists(parent / 'manifest.json'),
                    f'--output is within a linked or already published directory: {parent}')
        require(not os.path.lexists(output), f'--output already exists: {output}')
        return output

    def stage_device_payload(self):
        from tools.android_resources import stage, verify_staging
        from tools.arena_runtime_assets import export_native_assets, read_module_index
        from tools.original_lua_bundle import ORIGINAL_BUNDLE_MD5

        output = self.build_destination(payload=True)
        require(self.checked('build/repro-prepared.json').is_file(), 'run full prepare before staging')
        revision, files = self.release_sources()
        require({'patches/offline.lua', 'patches/lua/OfflineBootstrap.lua', ARENA_INDEX} <= files.keys(),
                'missing archived offline Lua bootstrap or arena index')
        module_index = files[ARENA_INDEX]
        modules = read_module_index(module_index)
        seed = None
        if self.args.seed_dir:
            seed = self.args.seed_dir.resolve(strict=True)
            require(not any(overlap(seed, path) for path in (output, *(self.checked(p).resolve() for p in SDK_REMOVALS))),
                    '--seed-dir must be separate from the device output and SDK rebuild directories')
            for name, (size, sha256) in seed_inventory(seed).items():
                verified(seed / name, size, sha256=sha256)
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
        index_sha = hashlib.sha256(module_index).hexdigest()
        cache = self.checked(f'build/arena-assets/staged/{index_sha}')
        native, _ = export_native_assets(self.snapshot, cache, modules=modules)
        with TemporaryDirectory(prefix='.device-stage-', dir=output.parent) as temporary:
            draft = Path(temporary) / 'payload'
            self.assemble_payload(draft, base, base_manifest, stub, native, revision, files, seed)
            count = self.verify_payload(draft)
            os.rename(draft, output)
        print(f'Device payload: {output}, {count} verified files, Git revision {revision or "working copy"}')

    def assemble_payload(self, draft, base, base_manifest, stub, native, revision, files, seed):
        entries = []

        def add(relative, path, layer):
            destination = draft / 'files' / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            if layer == 'official-base' and destination.suffix != '.json':
                link_or_copy_original(path, destination)
            else:
                read_only_copy(path, destination)
            entries.append({'path': relative, 'bytes': destination.stat().st_size,
                            'sha256': digest(destination), 'layer': layer})

        overlay = 'Bundles/' + stub.name
        for row in base_manifest['files']:
            relative = row['path']
            if relative == overlay:
                add(relative, stub, 'login-stub')
            else:
                add(relative, base / relative, 'official-base')
        require(sum(row['layer'] == 'login-stub' for row in entries) == 1,
                'staged base does not include the loose official logic bundle')
        source_paths = {}
        for relative, payload in sorted(files.items()):
            if relative.endswith('/LoginScriptList.lua'):
                continue
            target = lua_target(relative)
            destination = draft / 'files' / target
            write(destination, payload)
            entries.append({'path': target, 'bytes': len(payload), 'sha256': hashlib.sha256(payload).hexdigest(),
                            'layer': 'offline-lua'})
            source_paths[target] = relative
        for path in sorted(native.iterdir()):
            add(f'{PHYSICAL_DIR}/{path.name}', path, 'original-physical-lua')
        if seed is not None:
            for name in sorted(SEED_FILES):
                add(f'{SEED_DIR}/{name}', seed / name, 'synthetic-seed')
        write(draft / 'manifest.json', encoded_json({
            'snapshot': int(SNAPSHOT), 'variant': self.args.variant, 'git_revision': revision,
            'lua_source_mode': 'git' if revision else 'working',
            'lua_source_paths': source_paths, 'original_apk_sha256': self.input['apk']['sha256'],
            'original_apk_signer_sha256': APK_CERT_SHA,
            'device_base_file_count': len(base_manifest['files']),
            'device_base_bytes': sum(row['size'] for row in base_manifest['files']),
            'arena_module_index_sha256': hashlib.sha256(files[ARENA_INDEX]).hexdigest(),
            'synthetic_seed': seed is not None,
            'files': entries,
        }))

    def verify_payload(self, path):
        root = path / 'files'
        manifest_path = path / 'manifest.json'
        require(path.is_dir() and not linked(path) and root.is_dir() and not linked(root),
                'device payload is missing a real files directory')
        require(manifest_path.is_file() and not linked(manifest_path)
                and {child.name for child in path.iterdir()} == {'files', 'manifest.json'},
                'device payload directory must contain files and manifest.json')
        manifest = read_json(manifest_path)
        require(isinstance(manifest, dict) and manifest.get('snapshot') == int(SNAPSHOT)
                and manifest.get('variant') == self.args.variant,
                'device manifest snapshot or variant mismatch')
        rows = manifest.get('files')
        require(isinstance(rows, list) and rows, 'device composite manifest is empty')
        require(manifest.get('original_apk_sha256') == self.input['apk']['sha256']
                and manifest.get('original_apk_signer_sha256') == APK_CERT_SHA,
                'device manifest differs from the frozen APK identity')
        layers = {name: {} for name in ('official-base', 'login-stub', 'offline-lua',
                                       'original-physical-lua', 'synthetic-seed')}
        paths = {}
        for row in rows:
            require(isinstance(row, dict), 'invalid device file row')
            relative, layer = row.get('path'), row.get('layer')
            require(isinstance(relative, str) and
                    all(re.fullmatch(r'[A-Za-z0-9_-][A-Za-z0-9_.-]*', part) and not part.endswith('.')
                        and not os.path.isreserved(part) for part in relative.split('/'))
                    and relative.lower() not in paths,
                    f'unsafe or duplicate device manifest path: {relative}')
            require(isinstance(layer, str) and layer in layers and type(row.get('bytes')) is int
                    and row['bytes'] > 0 and is_sha256(row.get('sha256')), f'invalid device file row: {relative}')
            paths[relative.lower()] = relative
            layers[layer][relative] = row

        expected_dirs = {parent for relative in paths.values() for parent in Path(relative).parents
                         if parent != Path('.')}
        actual, dirs = set(), set()
        for parent, subdirs, filenames in root.walk():
            for name in (*subdirs, *filenames):
                target = parent / name
                require(not linked(target), f'linked device path: {target.relative_to(root)}')
                if name in subdirs:
                    dirs.add(target.relative_to(root))
                else:
                    require(target.is_file(), f'non-file device path: {target.relative_to(root)}')
                    actual.add(target.relative_to(root).as_posix())
        require(actual == set(paths.values()), 'device files differ from the composite manifest')

        original = self.verify_official_base(root, manifest, layers['official-base'], layers['login-stub'])
        modules = self.verify_lua_sources(root, manifest, layers['offline-lua'])
        self.verify_physical_modules(root, modules, layers['original-physical-lua'])
        self.verify_seed_layer(root, manifest.get('synthetic_seed'), layers['synthetic-seed'])
        require(dirs == expected_dirs, 'device directories differ from the composite manifest')
        for row in rows:
            relative = row['path']
            verified(root / relative, row['bytes'], md5=original.get(relative), sha256=row['sha256'])
        print(f'Device hashes verified: {len(rows)}')
        return len(rows)

    def verify_official_base(self, root, manifest, files, stub):
        from tools.android_resources import load_packed_keys
        from tools.original_lua_bundle import ORIGINAL_BUNDLE_MD5, ORIGINAL_BUNDLE_SIZE

        stub_path = f'Bundles/{ORIGINAL_BUNDLE_MD5}.bundle'
        require(set(stub) == {stub_path} and stub[stub_path]['sha256'] == STUB_SHA
                and stub[stub_path]['bytes'] == ORIGINAL_BUNDLE_SIZE,
                'device login stub is missing or differs from the fixed overlay')
        packed_path = 'PlayerAssets/playerassets.json'
        require(packed_path in files, 'official base packed index is missing')
        size, md5 = APK_PLAYER_ASSETS['playerassets.json']
        packed = load_packed_keys(verified(root / packed_path, size, md5=md5))
        official = {f'PlayerAssets/{name}': pair for name, pair in APK_PLAYER_ASSETS.items()}
        version = self.frozen['update_info']
        version_path = 'Bundles/versions.json'
        official[version_path] = (version['size'], version['hash'])
        for row in self.frozen['version_data']['data']:
            official['Bundles/' + self.frozen['catalog_remote_names'][row['name']]] = (row['size'], row['hash'])
        for row in self.frozen['bundles']:
            md5 = row['hash']
            if md5 not in packed:
                official[f'Bundles/{md5}.bundle'] = (row['size'], md5)
        require(set(official) == files.keys() | stub.keys()
                and all(files[name]['bytes'] == size for name, (size, _) in official.items() if name in files)
                and files[version_path]['sha256'] == VERSION_SHA,
                'official base paths, bytes or frozen version are incomplete')
        require(type(manifest.get('device_base_file_count')) is int
                and manifest['device_base_file_count'] == len(official)
                and type(manifest.get('device_base_bytes')) is int
                and manifest['device_base_bytes'] == sum(size for size, _ in official.values()),
                'official base counts differ from the fixed APK and frozen bundle index')
        return {name: official[name][1] for name in files}

    def verify_lua_sources(self, root, manifest, entries):
        from tools.arena_runtime_assets import read_module_index

        require({'o', lua_target(ARENA_INDEX), lua_target('patches/lua/OfflineBootstrap.lua')} <= entries.keys(),
                'offline Lua bootstrap or arena index is missing')
        paths = manifest.get('lua_source_paths')
        require(isinstance(paths, dict) and paths.keys() == entries.keys()
                and all(isinstance(source, str) and LUA_SOURCE_PATH.fullmatch(source)
                        and not source.endswith('/LoginScriptList.lua') and target == lua_target(source)
                        for target, source in paths.items()), 'Lua source paths differ from the offline Lua layer')
        mode, revision = manifest.get('lua_source_mode'), manifest.get('git_revision')
        require(mode in ('working', 'git'), 'missing or invalid Lua source mode')
        require('git_revision' in manifest and
                (revision is None if mode == 'working' else
                 isinstance(revision, str) and re.fullmatch(r'[0-9a-f]{40}', revision)), 'invalid Git revision')
        if mode == 'git':
            commit, sources = self.git_sources(revision)
            digests = {lua_target(source): hashlib.sha256(contents).hexdigest()
                       for source, contents in sources.items() if not source.endswith('/LoginScriptList.lua')}
            require(revision == commit and digests == {target: row['sha256'] for target, row in entries.items()},
                    'offline Lua paths or bytes differ from the recorded Git revision')
        index = root / lua_target(ARENA_INDEX)
        index_sha = manifest.get('arena_module_index_sha256')
        require(is_sha256(index_sha) and index_sha == entries[lua_target(ARENA_INDEX)]['sha256'],
                'physical Lua index SHA-256 differs from the packed offline Lua index')
        return read_module_index(verified(index, sha256=index_sha).read_bytes())

    def verify_physical_modules(self, root, modules, entries):
        from tools.arena_runtime_assets import BUNDLES

        provenance_path = f'{PHYSICAL_DIR}/provenance.json'
        require(set(entries) == {provenance_path, *(f'{PHYSICAL_DIR}/{name}' for name in modules)},
                'physical Lua paths differ from the packaged arena module index')
        provenance = read_json(root / provenance_path)
        require(isinstance(provenance, dict) and provenance.get('snapshot') == int(SNAPSHOT)
                and provenance.get('source') == 'Official Android AssetBundle TextAsset.m_Script bytes'
                and provenance.get('moduleCount') == len(modules)
                and provenance.get('nativeBytesTotal') ==
                sum(entries[f'{PHYSICAL_DIR}/{name}']['bytes'] for name in modules),
                'physical Lua provenance does not match the frozen snapshot or module totals')
        rows = provenance.get('modules')
        require(isinstance(rows, list) and len(rows) == len(modules)
                and all(isinstance(row, dict) and isinstance(row.get('name'), str) for row in rows)
                and {row['name'] for row in rows} == modules.keys(),
                'physical Lua provenance has missing or duplicate module entries')
        for row in rows:
            name = row['name']
            bundle = modules[name]
            relative = f'{PHYSICAL_DIR}/{name}'
            expected = entries[relative]
            require(row.get('bundle') == bundle and (row.get('bundleMd5'), row.get('bundleBytes')) == BUNDLES[bundle]
                    and row.get('nativeBytes') == expected['bytes'] and row.get('nativeSha256') == expected['sha256'],
                    f'physical Lua provenance differs for {name}')
            with (root / relative).open('rb') as stream:
                require(stream.read(5) == b'\x1bLua\x00', f'physical Lua is not original Android bytecode: {name}')

    def verify_seed_layer(self, root, present, entries):
        require(type(present) is bool and
                set(entries) == ({f'{SEED_DIR}/{name}' for name in SEED_FILES} if present else set()),
                'device seed layer is absent, unexpected or incomplete')
        if present:
            for name, expected in seed_inventory(root / SEED_DIR).items():
                row = entries[f'{SEED_DIR}/{name}']
                require((row['bytes'], row['sha256']) == expected, f'device seed does not match its manifest: {name}')

    def verify_device_payload(self):
        self.verify_payload(self.checked(self.args.output))

    def import_existing_archive(self):
        from tools.account_archive import verify_archive
        from tools.archive_seed import export_seed

        args = self.args
        original = args.archive.resolve(strict=True)
        output = self.build_destination(payload=False)
        options = {}
        for name in ('home_archive', 'chapter_archive', 'extended_archive', 'shop_archive'):
            source = getattr(args, name)
            if source is not None:
                options[name] = source.resolve(strict=True)
        for source in dict.fromkeys((original, *options.values())):
            require(not overlap(output, source), '--output overlaps a read-only capture input')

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
    command.add_argument('--sdk-cache', type=Path, help='read-only directory containing original Google SDK ZIPs')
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
                       help='new unreserved directory directly below the work build directory')
    verify = sub.add_parser('verify-device-payload', help='verify the host directory against the composite manifest')
    verify.add_argument('--output', type=Path, default=Path('build/device-payload'),
                        help='device payload directory inside this work root')
    archive = sub.add_parser('import-existing-archive', help='verify and export a user-supplied capture locally')
    archive.add_argument('--archive', required=True, type=Path)
    archive.add_argument('--output', required=True, type=Path, help='new directory inside the work build directory')
    for name in ('home', 'chapter', 'extended', 'shop'):
        archive.add_argument(f'--{name}-archive', type=Path)
    return command


def main():
    args = parser().parse_args()
    try:
        work = Work(args)
        if args.action in ('verify-device-payload', 'import-existing-archive'):
            # These commands only read their inputs and do not need a materialized workspace.
            sys.dont_write_bytecode = True
            sys.path.insert(0, str(SOURCE))
        else:
            if args.action == 'stage-device-payload':
                work.build_destination(payload=True)
            work.bootstrap()
            if args.action == 'bootstrap':
                return 0
            # Package provenance with the current release tools, even if the work root was
            # materialized by an earlier release. The selected Lua bytes remain explicit.
            sys.path.insert(0, str(SOURCE if args.action == 'stage-device-payload' else work.root))
        getattr(work, args.action.replace('-', '_'))()
    except (ReproductionError, OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as error:
        print(f'reproduce: {error}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
