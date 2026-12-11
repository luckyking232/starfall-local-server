local path = CS.UnityEngine.Application.persistentDataPath
local entryLog = io.open(path .. "/offline_mail_cache_report.txt", "w")
if entryLog then
  entryLog:write("entry\n")
  entryLog:close()
end
local offline = assert(loadfile(path .. "/o.release.lua"))()
local afterLog = io.open(path .. "/offline_mail_cache_report.txt", "a")
if afterLog then
  afterLog:write("after-release " .. type(offline) .. "\n")
  afterLog:close()
end
assert(loadfile(path .. "/offline_mail_cache_probe.lua"))(offline)
