"""Research deployment only; set COMMIT after the independent review approves it."""
import hashlib
import json
import re
import subprocess
from pathlib import Path

COMMIT = '4e611ebddf7afec41758fb40b4c01f7be93718d1'
OLD_COMMIT = '28457fdeffdb2f126e7319474a2a9862981a7b51'
SLOT = 'arena-practice-native'
ROOT = Path(__file__).resolve().parents[2]
WORK = Path(__file__).resolve().parent
ADB = r'C:/Program Files/Netease/MuMu/nx_main/adb.exe'
SERIAL = '127.0.0.1:16384'
BASE = '/sdcard/Android/data/cn.haoplay.game.and.elpis/files/'
RAW = ROOT / 'build/pytest-arena-solver-native/134405862109014364'


def adb_bytes(*args):
    return subprocess.run([ADB, '-s', SERIAL, *args], capture_output=True, check=True).stdout


def adb(*args):
    return adb_bytes(*args).decode('utf-8', errors='replace')


def retained(name, data):
    target = WORK / name
    if target.exists():
        assert target.read_bytes() == data, 'existing protected evidence differs: ' + name
    else:
        target.write_bytes(data)
    return target


def sha(data):
    return hashlib.sha256(data).hexdigest()


def deploy_release(manifest):
    release = ROOT / 'build/releases' / manifest['commit'][:12]
    for entry in manifest['files']:
        local = release / entry['path']
        assert sha(local.read_bytes()) == entry['sha256']
        remote = BASE + ('o.codex-approved.lua' if entry['path'] == 'o' else 'StarfallOffline/' + entry['path'])
        adb('push', str(local), remote)
        assert adb('shell', 'sha256sum', remote).split()[0] == entry['sha256']


def main():
    assert re.fullmatch(r'[0-9a-f]{40}', COMMIT), 'reviewed immutable commit must be set first'
    manifest = json.loads((ROOT / 'build/releases' / COMMIT[:12] / 'manifest.json').read_text(encoding='utf-8'))
    old = json.loads((ROOT / 'build/releases' / OLD_COMMIT[:12] / 'manifest.json').read_text(encoding='utf-8'))
    assert manifest['commit'] == COMMIT and old['commit'] == OLD_COMMIT and len(old['files']) == 41
    provenance = json.loads((RAW / 'provenance.json').read_text(encoding='utf-8'))
    assert provenance['moduleCount'] == len(provenance['modules']) == 341
    assert provenance['nativeBytesTotal'] == 19438731
    for row in provenance['modules']:
        assert re.fullmatch(r'[A-Za-z0-9_]+\.lua', row['name'])
        data = (RAW / row['name']).read_bytes()
        assert data[:5] == b'\x1bLua\x00' and len(data) == row['nativeBytes'] and sha(data) == row['nativeSha256']
    harness = WORK / 'arena-practice-native.lua'
    harness.write_text((WORK / 'arena-practice-native-harness.template.lua').read_text(encoding='utf-8').replace('@REVIEWED_COMMIT@', COMMIT), encoding='utf-8', newline='\n')
    selector = WORK / 'arena-practice-profile-slot.txt'
    selector.write_text(SLOT, encoding='ascii')
    assert 'uid=2000(shell)' in adb('shell', 'id')
    previous_pid = adb('shell', 'pidof', 'cn.haoplay.game.and.elpis').strip()
    adb('shell', 'am', 'force-stop', 'cn.haoplay.game.and.elpis')
    changed = False
    previous_slot = None
    previous_loader = None
    try:
        print(adb('root').strip(), flush=True)
        adb('wait-for-device')
        previous_slot = adb_bytes('exec-out', 'cat', BASE + 'StarfallOffline/profile-slot.txt')
        assert previous_slot == b'mini1-ui-calibration'
        previous_loader = adb_bytes('exec-out', 'cat', BASE + 'o')
        retained('arena-practice-previous-o.lua', previous_loader)
        protections = [
            ('archive', 'archive-after-formal-boot.json', 509),
            ('historical-mini1-research', 'mini1-after-market-cold.json', 613),
            ('historical-mini2-research', 'market-after-cold.json', 629),
            ('music-research', 'music-after-cold.json', 614),
        ]
        protected = {}
        for slot, expected, revision in protections:
            data = adb_bytes('exec-out', 'cat', BASE + 'StarfallOffline/' + slot + '/profile.json')
            assert data == (WORK / expected).read_bytes()
            assert json.loads(data)['revision'] == revision
            retained('arena-practice-before-' + slot + '.json', data)
            protected[slot] = {'revision': revision, 'sha256': sha(data)}
        source = adb_bytes('exec-out', 'cat', BASE + 'StarfallOffline/mini1-ui-calibration/profile.json')
        retained('arena-practice-before-calibration.json', source)
        seed = json.loads(source)
        assert seed['revision'] == 606 and not seed['profile'].get('historicalMiniGames')
        assert not seed['profile'].get('historicalMarkets') and not seed['profile'].get('localArena')
        assert seed['profile']['testFixture']['localSimulation']
        seed['profile']['testFixture']['purpose'] = 'Original arena UI and authoritative local NPC battle/record acceptance; no scripted outcome or generated rewards'
        seed['profile']['testFixture']['copiedFrom'] = 'Preserved mini1-ui-calibration revision606; all earned historical and formal slots retained separately'
        seed_path = WORK / 'arena-practice-starting-profile.json'
        seed_path.write_text(json.dumps(seed, ensure_ascii=False, separators=(',', ':')), encoding='utf-8', newline='\n')
        exists = subprocess.run([ADB, '-s', SERIAL, 'shell', 'test', '-e', BASE + 'StarfallOffline/' + SLOT + '/profile.json'], capture_output=True)
        assert exists.returncode == 1, 'research slot already exists; never overwrite it'
        for entry in old['files']:
            remote = BASE + ('o.codex-approved.lua' if entry['path'] == 'o' else 'StarfallOffline/' + entry['path'])
            assert adb('shell', 'sha256sum', remote).split()[0] == entry['sha256']
        adb('shell', 'mkdir', '-p', BASE + 'StarfallOffline/arena-assets', BASE + 'StarfallOffline/' + SLOT)
        adb('push', str(RAW), BASE + 'StarfallOffline/arena-assets/')
        raw_root = BASE + 'StarfallOffline/arena-assets/134405862109014364/'
        lines = adb('shell', 'sha256sum', raw_root + '*.lua').splitlines()
        actual = {line.split()[-1].rsplit('/', 1)[-1]: line.split()[0] for line in lines}
        assert len(actual) == 341
        for row in provenance['modules']:
            assert actual[row['name']] == row['nativeSha256']
        changed = True
        deploy_release(manifest)
        adb('push', str(seed_path), BASE + 'StarfallOffline/' + SLOT + '/profile.json')
        for name in ['report.txt', 'wire.json', 'win_before.json', 'win_after.json', 'lose_before.json', 'lose_after.json', 'defense_before.json', 'defense_after.json']:
            remote = BASE + 'offline_arena_practice_' + name
            adb('shell', 'touch', remote)
            adb('shell', 'chmod', '666', remote)
        adb('push', str(selector), BASE + 'StarfallOffline/profile-slot.txt')
        adb('push', str(harness), BASE + 'o')
        record = {'commit': COMMIT, 'files': len(manifest['files']), 'bytes': sum(e['bytes'] for e in manifest['files']),
                  'rawModules': 341, 'rawBytes': 19438731, 'slot': SLOT, 'sourceRevision': 606,
                  'previousGamePid': previous_pid, 'protected': protected, 'runtimeUid': 2000}
        (WORK / 'arena-practice-deployment.json').write_text(json.dumps(record, indent=2) + '\n', encoding='utf-8')
        print(json.dumps(record, separators=(',', ':')), flush=True)
    except BaseException:
        if changed:
            deploy_release(old)
            old_selector = WORK / 'arena-practice-rollback-slot.txt'
            old_selector.write_bytes(previous_slot)
            adb('push', str(old_selector), BASE + 'StarfallOffline/profile-slot.txt')
            rollback = WORK / 'arena-practice-rollback-o.lua'
            rollback.write_bytes(previous_loader)
            adb('push', str(rollback), BASE + 'o')
            print('rolledBackTo28457fd=true noGameRelaunch=true', flush=True)
        raise
    finally:
        print(adb('unroot').strip(), flush=True)
        adb('wait-for-device')
        assert 'uid=2000(shell)' in adb('shell', 'id')
        print('runtimeShellUID2000=true', flush=True)
    print(adb('shell', 'am', 'start', '-n', 'dev.fallstar.offline.bridge/.MainActivity', '-f', '0x20000000', '--es', 'automode', 'game').strip(), flush=True)


if __name__ == '__main__':
    main()
