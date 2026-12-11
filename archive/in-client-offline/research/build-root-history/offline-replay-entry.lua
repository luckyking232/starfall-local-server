local root = CS.UnityEngine.Application.persistentDataPath
assert(loadfile(root .. "/o.release.lua"))()
assert(loadfile(root .. "/offline_battle_replay_probe.lua"))()
