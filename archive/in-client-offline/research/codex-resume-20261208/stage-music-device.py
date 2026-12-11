import hashlib
import json
import subprocess
from pathlib import Path

COMMIT = '848986888a9e0b231a6325636ff8d134282e822c'
SLOT = 'music-research'
ROOT = Path(__file__).resolve().parents[2]
WORK = Path(__file__).resolve().parent
RELEASE = ROOT / 'build' / 'releases' / COMMIT[:12]
ADB = r'C:/Program Files/Netease/MuMu/nx_main/adb.exe'
BASE = '/sdcard/Android/data/cn.haoplay.game.and.elpis/files/'

def adb(*args, check=True):
    r = subprocess.run([ADB, '-s', '127.0.0.1:16384', *args], capture_output=True, check=check)
    return r.stdout.decode('utf-8', errors='replace')

manifest = json.loads((RELEASE / 'manifest.json').read_text(encoding='utf-8'))
assert manifest['commit'] == COMMIT and len(manifest['files']) == 34
assert (WORK / 'music-preferences-acceptance.lua').is_file()
adb('shell', 'am', 'force-stop', 'cn.haoplay.game.and.elpis')
try:
    print(adb('root').strip(), flush=True)
    adb('wait-for-device')
    slot = adb('shell', 'cat', BASE + 'StarfallOffline/profile-slot.txt').strip()
    assert slot == 'historical-mini2-research'
    for remote, local in [
        ('StarfallOffline/historical-mini2-research/profile.json', WORK / 'mini2-before-music.json'),
        ('StarfallOffline/archive/profile.json', WORK / 'archive-before-music.json'),
        ('offline_historical_mini2_report.txt', ROOT / 'outputs' / 'offline-historical-mini2-report.txt'),
        ('mini2-first-physics-failure.json', WORK / 'mini2-first-physics-failure-root-verified.json'),
    ]:
        adb('pull', BASE + remote, str(local))
    formal = WORK / 'archive-before-music.json'
    assert formal.read_bytes() == (WORK / 'archive-after-formal-boot.json').read_bytes()
    print('formalProtectedSHA=' + hashlib.sha256(formal.read_bytes()).hexdigest(), flush=True)
    assert (WORK / 'mini2-first-physics-failure-root-verified.json').read_bytes() == (WORK / 'mini2-first-physics-failure.json').read_bytes()
    print('physicsAppReadOnlyRelayEqualsOriginalPrivateFile=true', flush=True)
    envelope = json.loads((WORK / 'mini2-before-music.json').read_text(encoding='utf-8'))
    profile = envelope['profile']
    assert profile['actor']['activeHandBookGrowId'] == 24041102
    assert not profile.get('historicalMiniGames')
    fixture = profile['testFixture']
    assert fixture['localSimulation']
    fixture['purpose'] = 'Original MusicWindow preference and playback acceptance; no granted music or list fixture'
    fixture['copiedFrom'] = 'historical-mini2-research after zero-settlement physics investigation'
    seed = WORK / 'music-starting-profile.json'
    seed.write_text(json.dumps(envelope, ensure_ascii=False, separators=(',', ':')), encoding='utf-8', newline='\n')
    target = BASE + 'StarfallOffline/' + SLOT
    r = subprocess.run([ADB, '-s', '127.0.0.1:16384', 'shell', 'test', '-e', target + '/profile.json'], capture_output=True)
    assert r.returncode == 1, 'new research slot already exists; do not overwrite'
    adb('shell', 'mkdir', '-p', target)
    adb('push', str(seed), target + '/profile.json')
    selector = WORK / 'music-profile-slot.txt'
    selector.write_text(SLOT, encoding='ascii')
    adb('push', str(selector), BASE + 'StarfallOffline/profile-slot.txt')
    for entry in manifest['files']:
        local = RELEASE / entry['path']
        assert hashlib.sha256(local.read_bytes()).hexdigest() == entry['sha256']
        remote = BASE + ('o.codex-approved.lua' if entry['path'] == 'o' else 'StarfallOffline/' + entry['path'])
        adb('push', str(local), remote)
        assert adb('shell', 'sha256sum', remote).split()[0] == entry['sha256']
    adb('push', str(WORK / 'music-preferences-acceptance.lua'), BASE + 'o')
    report = BASE + 'offline_music_preferences_report.txt'
    adb('shell', 'touch', report)
    adb('shell', 'chmod', '666', report)
    print('deployed=' + COMMIT + ' files=34 bytes=' + str(sum(v['bytes'] for v in manifest['files'])) + ' allDeviceSHA256Verified=true slot=' + SLOT, flush=True)
finally:
    print(adb('unroot').strip(), flush=True)
    adb('wait-for-device')
    print(adb('shell', 'id').strip(), flush=True)
print(adb('shell', 'am', 'start', '-n', 'dev.fallstar.offline.bridge/.MainActivity', '-f', '0x20000000', '--es', 'automode', 'game').strip(), flush=True)
