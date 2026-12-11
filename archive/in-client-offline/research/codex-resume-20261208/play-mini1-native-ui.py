import json,subprocess,time
from pathlib import Path
adb=r'C:/Program Files/Netease/MuMu/nx_main/adb.exe'
points=json.loads((Path(__file__).parent/'mini1-native-controls.json').read_text(encoding='utf-8'))
assert len(points)==9 and all(300<p['x']<1300 and 200<p['y']<860 for p in points)
def run(*a):subprocess.run([adb,'-s','127.0.0.1:16384',*a],capture_output=True,check=True)
run('shell','input','swipe','313','55','313','55','250')
start=time.monotonic();clicks=0
while time.monotonic()-start<32:
    p=points[clicks%9];x=str(round(p['x']));y=str(round(p['y']))
    run('shell','input','swipe',x,y,x,y,'120')
    clicks+=1
print('actualADBGridGestures='+str(clicks)+' hostElapsedSeconds='+str(round(time.monotonic()-start,3))+' noLuaGameplayCalls=true')
