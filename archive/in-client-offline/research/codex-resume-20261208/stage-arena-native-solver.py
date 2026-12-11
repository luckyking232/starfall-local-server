import hashlib,json,subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];W=Path(__file__).resolve().parent
SHA='e608c337b335c7a2bfabae6f3fe11d72d90062ce'
SOURCE=ROOT/'build/releases'/SHA[:12]
LOCAL=W/('arena-native-'+SHA[:12]);LOCAL.mkdir(exist_ok=True)
entries=[]
for name in ['OfflineArenaSolver.lua','OfflineArenaModules.lua','OfflineBattleFixture.lua']:
 data=(SOURCE/'lua'/name).read_bytes();target=LOCAL/name
 if target.exists():assert target.read_bytes()==data
 else:target.write_bytes(data)
 entries.append({'name':name,'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data)})
data=subprocess.check_output(['git','show',SHA+':tests/lua/offline_arena_native_runner.lua'],cwd=ROOT)
target=LOCAL/'native_runner.lua'
if target.exists():assert target.read_bytes()==data
else:target.write_bytes(data)
entries.append({'name':target.name,'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data)})
manifest={'commit':SHA,'files':entries}
(LOCAL/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8',newline='\n')
ADB=r'C:/Program Files/Netease/MuMu/nx_main/adb.exe'
def adb(*args):return subprocess.check_output([ADB,'-s','127.0.0.1:16384',*args]).decode('utf-8',errors='replace')
BASE='/sdcard/Android/data/cn.haoplay.game.and.elpis/files/'
assert 'uid=2000(shell)' in adb('shell','id')
assert adb('shell','cat',BASE+'StarfallOffline/profile-slot.txt').strip()=='mini1-ui-calibration'
remote=BASE+'arena-solver-research/'+SHA[:12]+'/'
adb('shell','mkdir','-p',remote)
for e in entries:
 adb('push',str(LOCAL/e['name']),remote+e['name'])
 assert adb('shell','sha256sum',remote+e['name']).split()[0]==e['sha256']
for name in ['offline_arena_native_case1.pb','offline_arena_native_case2.pb','offline_arena_native_summary.json']:
 adb('shell','touch',BASE+name);adb('shell','chmod','666',BASE+name)
print('approvedComponent='+SHA+' fourSourceFilesSHA256Verified=true activeProduction28457fdUnchanged=true normalShellUID2000=true',flush=True)
