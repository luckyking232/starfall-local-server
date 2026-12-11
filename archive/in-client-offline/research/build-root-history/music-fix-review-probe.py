import subprocess
import tempfile
from pathlib import Path


root = Path(__file__).resolve().parents[1]
lua = Path("C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe")
launcher = (root / "tests/lua/offline_bootstrap_test.lua").read_text(encoding="utf-8")
fixture = (root / "tests/lua/offline_music_preferences_test.lua").read_text(encoding="utf-8")
entry = '  if case == "window" then\n    zero("clean archive read"'
fixture = fixture[:fixture.index(entry)] + """  if case == "empty-clean" then
    local profile = store.load()
    profile.storyData.storyList = {STORY, A}
    store.save(profile)
    zero("clean nil preferences match raw by inherited fields", function()
      local reply = send(READ, {newStory = 0}, 0)
      eq(reply.bytes, rawStory, "mixed existing and inherited fields allow exact raw replay")
      array(reply.body.staredSoundLst, {A}, "inherited favorite bundle")
      array(reply.body.soundPlaylist, {DEFAULT, B}, "inherited playlist bundle")
      eq(store.load().storyData.staredSoundLst, nil, "raw replay has no store mutation")
      eq(store.load().storyData.extension.token, "retained", "raw replay retains extension")
    end)
    print("FRESH_REVIEW raw overlay matches exact archive bytes with zero writes")
  else
    local lateSuccess, lateErrors = 0, 0
    Net.Send(STAR, {soundId = A, opType = 1}, function() lateSuccess = lateSuccess + 1 end, function(code)
      eq(code, -1000, "late error uses explicit refusal")
      lateErrors = lateErrors + 1
    end, 1201)
    local delayed = take()
    operate(STAR, A, 2, 0, 1202)
    local profile = store.load()
    local key = "music:" .. STAR .. ":" .. slot .. ":" .. offline.transactionSession .. ":1201"
    array(profile.processed_transactions[key].result.staredSoundLst, {A}, "historical receipt captured")
    profile.storyData.soundPlaylist = false
    store.save(profile)
    zero("late refusal is only delivery", function()
      delayed()
      flush()
      eq(lateSuccess, 0, "no success callback")
      eq(lateErrors, 1, "old distinct waiter got one failure")
      eq(#waiter.waitMsgTable, 0, "old distinct waiter released")
      eq(commands[#commands].head.sequence, 1201, "old response identity retained")
      eq(commands[#commands].bytes, "", "refusal has no preference body")
      array(store.load().processed_transactions[key].result.staredSoundLst, {A}, "delivery refusal keeps saved original receipt")
      array(MusicPlaybackData.GetFavorites(), {}, "newer cancellation remains cached")
    end)
    profile = store.load()
    profile.storyData.soundPlaylist = {DEFAULT}
    store.save(profile)
    waiter.Destroy()
    zero("replay after repair", function()
      array(operate(STAR, A, 1, 0, 1201).staredSoundLst, {}, "repair replay exposes newer projection")
      array(store.load().processed_transactions[key].result.staredSoundLst, {A}, "repair replay keeps saved original receipt")
    end)
    print("FRESH_REVIEW distinct late refusal and later replay preserve newer cache and original receipt")
  end
end
"""

with tempfile.TemporaryDirectory(dir=root / "build", prefix="music-fix-review-") as path:
    work = Path(path)
    source = work / "bootstrap.lua"
    probe = work / "fixture.lua"
    source.write_text(launcher.replace('root .. "/tests/lua/offline_music_preferences_test.lua"', f'"{probe.as_posix()}"'), encoding="utf-8")
    probe.write_text(fixture, encoding="utf-8")
    for case in ("empty-clean", "damaged-delivery"):
        data = work / case
        data.mkdir()
        result = subprocess.run([str(lua), str(source), root.as_posix(), "music-" + case, data.as_posix()], cwd=root, check=False, capture_output=True, text=True, encoding="utf-8", errors="replace")
        for line in result.stdout.splitlines():
            if line.startswith(("FRESH_REVIEW", "OFFLINE_MUSIC")):
                print(line)
        if result.returncode:
            raise SystemExit(result.stderr or result.stdout)
