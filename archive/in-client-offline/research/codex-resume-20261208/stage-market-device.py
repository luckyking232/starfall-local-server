import hashlib
import json
import subprocess
from pathlib import Path

COMMIT = '28457fdeffdb2f126e7319474a2a9862981a7b51'
SLOT = 'historical-mini2-research'
ROOT = Path(__file__).resolve().parents[2]
WORK = Path(__file__).resolve().parent
RELEASE = ROOT / 'build/releases' / COMMIT[:12]
ADB = r'C:/Program Files/Netease/MuMu/nx_main/adb.exe'
BASE = '/sdcard/Android/data/cn.haoplay.game.and.elpis/files/'

def adb(*args):
    r = subprocess.run([ADB, '-s', '127.0.0.1:16384', *args], capture_output=True, check=True)
    return r.stdout.decode('utf-8', errors='replace')

manifest = json.loads((RELEASE / 'manifest.json').read_text(encoding='utf-8'))
assert manifest['commit'] == COMMIT and len(manifest['files']) == 41
assert 'MINI1_NATIVE_COLD status=OK' in (ROOT / 'outputs/offline-historical-mini1-report.txt').read_text(encoding='utf-8')
harness = WORK / 'historical-market-acceptance.lua'
script = (WORK / 'historical-mini1-acceptance.lua').read_text(encoding='utf-8')
script = script.replace('historical-mini1-research', SLOT).replace('offline_historical_mini1', 'offline_historical_market').replace('version=e1830f6', 'version=28457fd')
harness.write_text(script, encoding='utf-8', newline='\n')
selector = WORK / 'market-profile-slot.txt'
selector.write_text(SLOT, encoding='ascii')
adb('shell', 'am', 'force-stop', 'cn.haoplay.game.and.elpis')
try:
    print(adb('root').strip(), flush=True)
    adb('wait-for-device')
    assert adb('shell', 'cat', BASE + 'StarfallOffline/profile-slot.txt').strip() == 'historical-mini1-research'
    for slot, output in [('historical-mini1-research', 'mini1-before-market.json'), ('historical-mini2-research', 'mini2-before-market.json'), ('music-research', 'music-before-market.json'), ('archive', 'archive-before-market.json')]:
        adb('pull', BASE + 'StarfallOffline/' + slot + '/profile.json', str(WORK / output))
    assert (WORK / 'archive-before-market.json').read_bytes() == (WORK / 'archive-after-formal-boot.json').read_bytes()
    assert (WORK / 'music-before-market.json').read_bytes() == (WORK / 'music-after-cold.json').read_bytes()
    assert (WORK / 'mini2-before-market.json').read_bytes() == (WORK / 'mini2-after-c01-cold.json').read_bytes()
    mini1 = json.loads((WORK / 'mini1-before-market.json').read_text(encoding='utf-8'))
    assert mini1['revision'] == 613
    mini2 = json.loads((WORK / 'mini2-before-market.json').read_text(encoding='utf-8'))
    assert mini2['revision'] == 615 and not mini2['profile'].get('historicalMarkets')
    assert sum(i['count'] for i in mini2['profile']['items'] if i['itemId'] == 21001002) == 700
    print('formalProtectedSHA=' + hashlib.sha256((WORK / 'archive-before-market.json').read_bytes()).hexdigest() + ' musicBytesUnchanged=true mini1Revision613Retained=true completedMini2Revision615ActualWheat700=true', flush=True)
    adb('push', str(selector), BASE + 'StarfallOffline/profile-slot.txt')
    for entry in manifest['files']:
        local = RELEASE / entry['path']
        assert hashlib.sha256(local.read_bytes()).hexdigest() == entry['sha256']
        remote = BASE + ('o.codex-approved.lua' if entry['path'] == 'o' else 'StarfallOffline/' + entry['path'])
        adb('push', str(local), remote)
        assert adb('shell', 'sha256sum', remote).split()[0] == entry['sha256']
    adb('push', str(harness), BASE + 'o')
    report = BASE + 'offline_historical_market_report.txt'
    adb('shell', 'touch', report)
    adb('shell', 'chmod', '666', report)
    print('deployed=' + COMMIT + ' files=41 bytes=' + str(sum(e['bytes'] for e in manifest['files'])) + ' allDeviceSHA256Verified=true slot=' + SLOT, flush=True)
finally:
    print(adb('unroot').strip(), flush=True)
    adb('wait-for-device')
    assert 'uid=2000(shell)' in adb('shell', 'id')
    print('runtimeShellUID2000=true', flush=True)
print(adb('shell', 'am', 'start', '-n', 'dev.fallstar.offline.bridge/.MainActivity', '-f', '0x20000000', '--es', 'automode', 'game').strip(), flush=True)
