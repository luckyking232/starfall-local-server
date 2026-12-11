import subprocess
import tempfile
from pathlib import Path


root = Path(__file__).resolve().parents[1]
baseline = "55093af7a078ab7f983bbb51bdd34d07feaee531"
lua = Path("C:/Program Files/lua-5.4.8_Win64_bin/lua54.exe")
launcher = (root / "tests/lua/offline_bootstrap_test.lua").read_text(encoding="utf-8")
fixture = (root / "tests/lua/offline_music_preferences_test.lua").read_text(encoding="utf-8")
with tempfile.TemporaryDirectory(dir=root / "build", prefix="music-review-") as path:
    work = Path(path)
    for module in ("OfflineBootstrap", "OfflineArchive"):
        raw = subprocess.check_output(["git", "show", f"{baseline}:patches/lua/{module}.lua"], cwd=root)
        (work / f"{module}.lua").write_bytes(raw)
    source = work / "bootstrap.lua"
    probe = work / "fixture.lua"
    source.write_text(launcher.replace('root .. "/tests/lua/offline_music_preferences_test.lua"', f'"{probe.as_posix()}"'), encoding="utf-8")
    for label, current_case, use_baseline, stage in (
        ("damaged candidate", "clean-local", False, "initial.storyData.staredSoundLst = true"),
        ("damaged baseline", "clean-local", True, "initial.storyData.staredSoundLst = true"),
        ("partial legacy candidate", "clean-local", False, "initial.storyData.storyList = nil"),
        ("partial legacy baseline", "clean-local", True, "initial.storyData.storyList = nil"),
    ):
        baseline_loader = ""
        if use_baseline:
            for module in ("OfflineBootstrap", "OfflineArchive"):
                baseline_loader += f'package.preload.{module} = assert(loadfile("{(work / (module + ".lua")).as_posix()}"))\n  '
        selected = fixture.replace("  profileModule.new_store(slot).save(initial)", f"  {stage}\n  {baseline_loader}profileModule.new_store(slot).save(initial)")
        cutoff = selected.index('  if case == "window" then\n    zero("clean archive read"')
        selected = selected[:cutoff] + """  local count, callbacks = #commands, 0
  Net.Send(READ, {newStory = 0}, function() callbacks = callbacks + 1 end)
  local ok, err = pcall(flush)
  local newest = #commands > count and commands[#commands] or nil
  local saved = store.load().storyData
  print(string.format("REVIEW archive=%s dispatched=%d callback=%d raw=%s hasStory=%s storyField=%s favoriteField=%s extra=%s", tostring(offline.archive.active), #commands-count, callbacks, tostring(newest and newest.bytes == rawStory), tostring(ActorData.GetStoryList()[STORY]), type(saved.storyList), type(saved.staredSoundLst), saved.extension and saved.extension.token or "missing"))
  if not ok then print("REVIEW error=" .. tostring(err)) end
end
"""
        probe.write_text(selected, encoding="utf-8")
        data = work / label.replace(" ", "-")
        data.mkdir()
        result = subprocess.run([str(lua), str(source), root.as_posix(), "music-" + current_case, data.as_posix()], cwd=root, check=False, capture_output=True, text=True, encoding="utf-8", errors="replace")
        print(f"{label} exit={result.returncode}", flush=True)
        for line in result.stdout.splitlines():
            if line.startswith("REVIEW"):
                print(line, flush=True)
        if result.returncode:
            print(result.stderr, flush=True)
