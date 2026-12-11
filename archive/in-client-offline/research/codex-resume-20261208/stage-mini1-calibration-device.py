import hashlib,json,subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];W=Path(__file__).resolve().parent
ADB=r'C:/Program Files/Netease/MuMu/nx_main/adb.exe';BASE='/sdcard/Android/data/cn.haoplay.game.and.elpis/files/'
SLOT='mini1-ui-calibration'
def adb(*args):return subprocess.check_output([ADB,'-s','127.0.0.1:16384',*args]).decode('utf-8',errors='replace')
report=adb('shell','cat',BASE+'offline_historical_market_report.txt')
assert 'MARKET_NATIVE_COLD status=OK version=28457fd oldSession=94 newSession=95' in report
seed=json.loads((W/'mini2-before-guard.json').read_text(encoding='utf-8'))
assert seed['revision']==600 and not seed['profile'].get('historicalMiniGames') and not seed['profile'].get('historicalMarkets')
seed['profile']['testFixture']['purpose']='Original Mini1 exit-confirm cancel and deferred-exit UI calibration only; no generated score or rewards'
seed['profile']['testFixture']['copiedFrom']='Preserved research initial revision600; earned Mini1/Mini2 and market archives untouched'
profile=W/'mini1-calibration-start.json';profile.write_text(json.dumps(seed,ensure_ascii=False,separators=(',',':')),encoding='utf-8',newline='\n')
harness=W/'mini1-ui-calibration.lua'
harness.write_text((W/'historical-market-acceptance.lua').read_text(encoding='utf-8').replace('historical-mini2-research',SLOT).replace('offline_historical_market','offline_mini1_calibration'),encoding='utf-8',newline='\n')
selector=W/'mini1-calibration-slot.txt';selector.write_text(SLOT,encoding='ascii')
adb('shell','am','force-stop','cn.haoplay.game.and.elpis')
try:
 print(adb('root').strip(),flush=True);adb('wait-for-device')
 assert adb('shell','cat',BASE+'StarfallOffline/profile-slot.txt').strip()=='historical-mini2-research'
 for remote,local in [('StarfallOffline/historical-mini2-research/profile.json',W/'market-after-cold.json'),('StarfallOffline/historical-mini1-research/profile.json',W/'mini1-after-market-cold.json'),('StarfallOffline/music-research/profile.json',W/'music-after-market-cold.json'),('StarfallOffline/archive/profile.json',W/'archive-after-market-cold.json'),('offline_historical_market_report.txt',ROOT/'outputs/offline-historical-market-report.txt')]:adb('pull',BASE+remote,str(local))
 assert json.loads((W/'market-after-cold.json').read_text(encoding='utf-8'))['revision']==629
 for current,expected in [('mini1-after-market-cold.json','mini1-before-market.json'),('music-after-market-cold.json','music-after-cold.json'),('archive-after-market-cold.json','archive-after-formal-boot.json')]:assert (W/current).read_bytes()==(W/expected).read_bytes()
 manifest=json.loads((ROOT/'build/releases/28457fdeffdb/manifest.json').read_text(encoding='utf-8'))
 for e in manifest['files']:
  target=BASE+('o.codex-approved.lua' if e['path']=='o' else 'StarfallOffline/'+e['path'])
  assert adb('shell','sha256sum',target).split()[0]==e['sha256']
 target=BASE+'StarfallOffline/'+SLOT
 check=subprocess.run([ADB,'-s','127.0.0.1:16384','shell','test','-e',target+'/profile.json'],capture_output=True)
 assert check.returncode==1,'calibration slot exists; do not overwrite'
 adb('shell','mkdir','-p',target);adb('push',str(profile),target+'/profile.json')
 adb('push',str(selector),BASE+'StarfallOffline/profile-slot.txt');adb('push',str(harness),BASE+'o')
 adb('shell','touch',BASE+'offline_mini1_calibration_report.txt');adb('shell','chmod','666',BASE+'offline_mini1_calibration_report.txt')
 print('approved28457fdSHA41Verified=true market629Kept=true mini1613Music614Formal509ByteIdentical=true isolatedCalibrationSlotCreated=true',flush=True)
finally:
 print(adb('unroot').strip(),flush=True);adb('wait-for-device');assert 'uid=2000(shell)' in adb('shell','id')
 print('runtimeShellUID2000=true',flush=True)
print(adb('shell','am','start','-n','dev.fallstar.offline.bridge/.MainActivity','-f','0x20000000','--es','automode','game').strip(),flush=True)
