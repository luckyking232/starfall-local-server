import hashlib
import json
import subprocess
from pathlib import Path

COMMIT = 'c01f0e77ee0b93734bead3b8ffd04094bccae80b'
SLOT = 'historical-mini2-research'
ROOT = Path(__file__).resolve().parents[2]
WORK = Path(__file__).resolve().parent
RELEASE = ROOT / 'build/releases' / COMMIT[:12]
ADB = r'C:/Program Files/Netease/MuMu/nx_main/adb.exe'
BASE = '/sdcard/Android/data/cn.haoplay.game.and.elpis/files/'

def adb(*args):
    return subprocess.check_output([ADB, '-s', '127.0.0.1:16384', *args]).decode('utf-8', errors='replace')

manifest = json.loads((RELEASE / 'manifest.json').read_text(encoding='utf-8'))
assert manifest['commit'] == COMMIT and len(manifest['files']) == 35
assert any(e['path'] == 'lua/OfflineHistoricalMini2Physics.lua' for e in manifest['files'])
assert 'MUSIC_COLD status=OK' in (ROOT / 'outputs/offline-music-preferences-report.txt').read_text(encoding='utf-8')
harness = WORK / 'historical-mini2-c01-acceptance.lua'
harness.write_text((WORK / 'historical-mini2-acceptance.lua').read_text(encoding='utf-8').replace('version=3186bcd', 'version=c01f0e7'), encoding='utf-8', newline='\n')
adb('shell', 'am', 'force-stop', 'cn.haoplay.game.and.elpis')
try:
    print(adb('root').strip(), flush=True)
    adb('wait-for-device')
    assert adb('shell', 'cat', BASE+'StarfallOffline/profile-slot.txt').strip() == 'music-research'
    for remote, local in [
        ('StarfallOffline/music-research/profile.json', WORK/'music-after-cold.json'),
        ('StarfallOffline/historical-mini2-research/profile.json', WORK/'mini2-before-guard.json'),
        ('StarfallOffline/archive/profile.json', WORK/'archive-before-mini2-guard.json'),
        ('offline_music_preferences_report.txt', ROOT/'outputs/offline-music-preferences-report.txt'),
    ]:
        adb('pull', BASE+remote, str(local))
    formal = (WORK/'archive-before-mini2-guard.json').read_bytes()
    assert formal == (WORK/'archive-after-formal-boot.json').read_bytes()
    assert (WORK/'mini2-before-guard.json').read_bytes() == (WORK/'mini2-before-music.json').read_bytes()
    p = json.loads((WORK/'mini2-before-guard.json').read_text(encoding='utf-8'))
    assert p['revision'] == 600 and not p['profile'].get('historicalMiniGames')
    print('formalProtectedSHA='+hashlib.sha256(formal).hexdigest()+' existingMini2Profile600Unchanged=true', flush=True)
    adb('push', str(WORK/'historical-mini2-profile-slot.txt'), BASE+'StarfallOffline/profile-slot.txt')
    for entry in manifest['files']:
        local = RELEASE/entry['path']
        assert hashlib.sha256(local.read_bytes()).hexdigest() == entry['sha256']
        remote = BASE+('o.codex-approved.lua' if entry['path']=='o' else 'StarfallOffline/'+entry['path'])
        adb('push', str(local), remote)
        assert adb('shell', 'sha256sum', remote).split()[0] == entry['sha256']
    adb('push', str(harness), BASE+'o')
    report=BASE+'offline_historical_mini2_report.txt'
    adb('shell', 'touch', report)
    adb('shell', 'chmod', '666', report)
    print('deployed='+COMMIT+' files=35 bytes='+str(sum(e['bytes'] for e in manifest['files']))+' allDeviceSHA256Verified=true slot='+SLOT, flush=True)
finally:
    print(adb('unroot').strip(), flush=True)
    adb('wait-for-device')
    assert 'uid=2000(shell)' in adb('shell', 'id')
    print('runtimeShellUID2000=true', flush=True)
print(adb('shell','am','start','-n','dev.fallstar.offline.bridge/.MainActivity','-f','0x20000000','--es','automode','game').strip(), flush=True)
