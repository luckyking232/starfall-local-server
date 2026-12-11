local originalRequire = require
local path = CS.UnityEngine.Application.persistentDataPath
local root = path .. "/StarfallOffline/lua/"
local modules = {OfflineProfile = true, OfflineMail = true}
require = function(name)
  if not modules[name] then
    return originalRequire(name)
  end
  local chunk, err = loadfile(root .. name .. ".lua")
  if not chunk then error(err) end
  return chunk()
end
CS.xasset.Assets.Updatable = false
CS.SDKManager.Instance.UseSDK = false
originalRequire("LoginMgr")
originalRequire("LoginData")
originalRequire("LoginService")
originalRequire("pb")
originalRequire("Proto")
local file = io.open(path .. "/offline_mail_cache_report.txt", "w")
if file then
  file:write("wire-entry\n")
  file:close()
end
local function mark(value)
  local file = io.open(path .. "/offline_mail_cache_report.txt", "a")
  if file then
    file:write(value .. "\n")
    file:close()
  end
end
local ok, err = xpcall(function()
  mark("store-begin")
  local store = require("OfflineProfile").new_store("archive")
  mark("store-created")
  local mail = require("OfflineMail").new(store)
  mark("mail-created")
  mail.initialize_profile()
  mark("init-end")
  assert(loadfile(path .. "/offline_mail_cache_probe.lua"))({mail = mail})
  mark("probe-end")
end, debug.traceback)
local result = io.open(path .. "/offline_mail_cache_report.txt", "a")
if result then
  result:write("wire-status=" .. tostring(ok) .. " " .. tostring(err) .. "\n")
  result:close()
end
