local root = CS.UnityEngine.Application.persistentDataPath
assert(loadfile(root .. "/o.release.lua"))()
assert(loadfile(root .. "/offline_ui_probe.lua"))()
