local path = CS.UnityEngine.Application.persistentDataPath
local file = io.open(path .. "/offline_expedition_probe.txt", "a")
if file then
  file:write("replay-entry\n")
  file:close()
end
_G.OfflineExpeditionReplayBootstrap = assert(loadfile(path .. "/o.release.lua"))()
assert(loadfile(path .. "/offline_expedition_probe.lua"))()
