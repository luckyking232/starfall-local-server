import hashlib
import json
import subprocess
from pathlib import Path

COMMIT='e1830f6a07043987526aaad81bf09fff26cb93f9'
SLOT='historical-mini1-research'
ROOT=Path(__file__).resolve().parents[2]
WORK=Path(__file__).resolve().parent
RELEASE=ROOT/'build/releases'/COMMIT[:12]
ADB=r'C:/Program Files/Netease/MuMu/nx_main/adb.exe'
BASE='/sdcard/Android/data/cn.haoplay.game.and.elpis/files/'

def adb(*args):
    r=subprocess.run([ADB,'-s','127.0.0.1:16384',*args],capture_output=True,check=True)
    return r.stdout.decode('utf-8',errors='replace')

manifest=json.loads((RELEASE/'manifest.json').read_text(encoding='utf-8'))
assert manifest['commit']==COMMIT and len(manifest['files'])==39
assert 'MINI_NATIVE_COLD status=OK version=c01f0e7' in (ROOT/'outputs/offline-mini2-guard-native-report.txt').read_text(encoding='utf-8')
seed=json.loads((WORK/'mini2-before-guard.json').read_text(encoding='utf-8'))
assert seed['revision']==600 and not seed['profile'].get('historicalMiniGames') and seed['profile']['testFixture']['localSimulation']
seed['profile']['testFixture']['purpose']='Original Mini1 native 30-second flower collection and reward acceptance; no generated flowers, score or rewards'
seed['profile']['testFixture']['copiedFrom']='historical-mini2-research revision600 before minigame settlements; completed mini2 slot kept separately'
seedPath=WORK/'mini1-starting-profile.json'
seedPath.write_text(json.dumps(seed,ensure_ascii=False,separators=(',',':')),encoding='utf-8',newline='\n')
selector=WORK/'mini1-profile-slot.txt';selector.write_text(SLOT,encoding='ascii')
harness=WORK/'historical-mini1-acceptance.lua'
text=(WORK/'historical-mini2-acceptance.lua').read_text(encoding='utf-8')
text=text.replace('historical-mini2-research',SLOT).replace('offline_historical_mini2','offline_historical_mini1').replace('version=3186bcd','version=e1830f6')
harness.write_text(text,encoding='utf-8',newline='\n')
adb('shell','am','force-stop','cn.haoplay.game.and.elpis')
try:
    print(adb('root').strip(),flush=True);adb('wait-for-device')
    assert adb('shell','cat',BASE+'StarfallOffline/profile-slot.txt').strip()=='historical-mini2-research'
    for remote,local in [
        ('StarfallOffline/historical-mini2-research/profile.json',WORK/'mini2-after-c01-cold.json'),
        ('StarfallOffline/music-research/profile.json',WORK/'music-before-mini1.json'),
        ('StarfallOffline/archive/profile.json',WORK/'archive-before-mini1.json'),
        ('offline_historical_mini2_report.txt',ROOT/'outputs/offline-historical-mini2-report.txt'),
    ]: adb('pull',BASE+remote,str(local))
    formal=(WORK/'archive-before-mini1.json').read_bytes()
    assert formal==(WORK/'archive-after-formal-boot.json').read_bytes()
    assert (WORK/'music-before-mini1.json').read_bytes()==(WORK/'music-after-cold.json').read_bytes()
    mini=json.loads((WORK/'mini2-after-c01-cold.json').read_text(encoding='utf-8'))
    assert mini['revision']==615 and mini['profile']['historicalMiniGames']['70060502']['70441002']['miniScore']==2025
    print('formalProtectedSHA='+hashlib.sha256(formal).hexdigest()+' musicSlotBytesUnchanged=true completedMini2Slot615Retained=true',flush=True)
    target=BASE+'StarfallOffline/'+SLOT
    check=subprocess.run([ADB,'-s','127.0.0.1:16384','shell','test','-e',target+'/profile.json'],capture_output=True)
    assert check.returncode==1,'new research slot exists; never overwrite'
    adb('shell','mkdir','-p',target)
    adb('push',str(seedPath),target+'/profile.json')
    adb('push',str(selector),BASE+'StarfallOffline/profile-slot.txt')
    for entry in manifest['files']:
        local=RELEASE/entry['path'];assert hashlib.sha256(local.read_bytes()).hexdigest()==entry['sha256']
        remote=BASE+('o.codex-approved.lua' if entry['path']=='o' else 'StarfallOffline/'+entry['path'])
        adb('push',str(local),remote)
        assert adb('shell','sha256sum',remote).split()[0]==entry['sha256']
    adb('push',str(harness),BASE+'o')
    report=BASE+'offline_historical_mini1_report.txt';adb('shell','touch',report);adb('shell','chmod','666',report)
    print('deployed='+COMMIT+' files=39 bytes='+str(sum(e['bytes'] for e in manifest['files']))+' allDeviceSHA256Verified=true slot='+SLOT,flush=True)
finally:
    print(adb('unroot').strip(),flush=True);adb('wait-for-device')
    assert 'uid=2000(shell)' in adb('shell','id');print('runtimeShellUID2000=true',flush=True)
print(adb('shell','am','start','-n','dev.fallstar.offline.bridge/.MainActivity','-f','0x20000000','--es','automode','game').strip(),flush=True)
