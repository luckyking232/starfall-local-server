import argparse, subprocess
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument("source");p.add_argument("--channel",choices=["battle","card","mini","mini1","music","market","mini1cal","arena"],default="battle");args=p.parse_args()
source=Path(args.source).resolve()
root=Path(__file__).resolve().parent
assert source.is_relative_to(root) and source.is_file() and source.suffix==".lua", "probe must be a local research Lua file"
remote="/sdcard/Android/data/cn.haoplay.game.and.elpis/files/"
adb="C:/Program Files/Netease/MuMu/nx_main/adb.exe"
serial="127.0.0.1:16384"
stem={"battle":"offline_battle_evidence","card":"offline_card_collection","mini":"offline_historical_mini2","mini1":"offline_historical_mini1","music":"offline_music_preferences","market":"offline_historical_market","mini1cal":"offline_mini1_calibration","arena":"offline_arena_practice"}[args.channel]
pending=remote+stem+"_command.pending.lua"
ready=remote+stem+"_command.lua"
for command in [["push",str(source),pending],["shell","mv",pending,ready]]:
 subprocess.run([adb,"-s",serial,*command],capture_output=True,check=True)
print("probeDroppedAtomically=true bytes="+str(source.stat().st_size))
