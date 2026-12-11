import json
import subprocess
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]
WORK=Path(__file__).resolve().parent
ADB=r'C:/Program Files/Netease/MuMu/nx_main/adb.exe'
BASE='/sdcard/Android/data/cn.haoplay.game.and.elpis/files/'
def adb(*args):
    return subprocess.check_output([ADB,'-s','127.0.0.1:16384',*args]).decode('utf-8',errors='replace')
assert 'MARKET_NATIVE_FINISHED realWrites=4' in adb('shell','cat',BASE+'offline_historical_market_report.txt')
oldPid=adb('shell','pidof','cn.haoplay.game.and.elpis').strip()
adb('shell','am','force-stop','cn.haoplay.game.and.elpis')
try:
    print(adb('root').strip(),flush=True);adb('wait-for-device')
    for remote,local in [
        ('StarfallOffline/historical-mini2-research/profile.json',WORK/'market-after-ui.json'),
        ('StarfallOffline/historical-mini1-research/profile.json',WORK/'mini1-during-market.json'),
        ('StarfallOffline/music-research/profile.json',WORK/'music-during-market.json'),
        ('StarfallOffline/archive/profile.json',WORK/'archive-during-market.json'),
        ('offline_market_acceptance_profile.json',WORK/'market-native-profile.json'),
        ('offline_market_acceptance_requests.json',WORK/'market-native-requests.json'),
        ('offline_historical_market_report.txt',ROOT/'outputs/offline-historical-market-report.txt'),
    ]: adb('pull',BASE+remote,str(local))
    assert (WORK/'market-after-ui.json').read_bytes()==(WORK/'market-native-profile.json').read_bytes()
    assert json.loads((WORK/'market-after-ui.json').read_text(encoding='utf-8'))['revision']==624
    for current,expected in [('mini1-during-market.json','mini1-before-market.json'),('music-during-market.json','music-after-cold.json'),('archive-during-market.json','archive-after-formal-boot.json')]:
        assert (WORK/current).read_bytes()==(WORK/expected).read_bytes()
    print('oldPID='+oldPid+' revision624=true nativeExpectedBytesMatch=true mini1MusicAndFormalBytesUnchanged=true',flush=True)
finally:
    print(adb('unroot').strip(),flush=True);adb('wait-for-device')
    assert 'uid=2000(shell)' in adb('shell','id');print('runtimeShellUID2000=true',flush=True)
print(adb('shell','am','start','-n','dev.fallstar.offline.bridge/.MainActivity','-f','0x20000000','--es','automode','game').strip(),flush=True)
