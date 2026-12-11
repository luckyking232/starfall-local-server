local originalRequire = require
local path = CS.UnityEngine.Application.persistentDataPath
local root = path .. "/StarfallOffline/lua/"
local function log(value)
  local file = io.open(path .. "/offline_profile_trace.txt", "a")
  if file then
    file:write(tostring(value) .. "\n")
    file:close()
  end
end
require = function(name)
  if name ~= "OfflineProfile" and name ~= "OfflineMail" then
    return originalRequire(name)
  end
  return assert(loadfile(root .. name .. ".lua"))()
end
CS.xasset.Assets.Updatable = false
CS.SDKManager.Instance.UseSDK = false
log("entry " .. tostring(_VERSION) .. " clock=" .. tostring(os.clock()))
local ok, err = xpcall(function()
  originalRequire("LoginMgr")
  originalRequire("LoginData")
  originalRequire("LoginService")
  local decode = Json.decode
  local depth = 0
  Json.decode = function(text, startPos)
    local outer = depth == 0
    depth = depth + 1
    if outer then
      log("decode-begin pos=" .. tostring(startPos) .. " char=" .. tostring(string.sub(text, startPos or 1, startPos or 1)))
    end
    local value, nextPos = decode(text, startPos)
    depth = depth - 1
    if outer then
      log("decode-end next=" .. tostring(nextPos) .. " clock=" .. tostring(os.clock()))
    end
    return value, nextPos
  end
  local store = require("OfflineProfile").new_store("archive")
  log("store-created")
  local profile = store.load()
  log("store-loaded actor=" .. tostring(profile ~= nil) .. " revision=" .. tostring(store.revision()) .. " clock=" .. tostring(os.clock()))
  local mail = require("OfflineMail").new(store)
  mail.initialize_profile()
  log("mail-initialized clock=" .. tostring(os.clock()))
  local response = mail.handlers.GetAllMailsReq({mailSeq = 0})
  log("mail-count=" .. tostring(#response.mails))
  local bootstrap = originalRequire("OfflineBootstrap")
  LeanTween.delayedCall(3, function()
    assert(loadfile(path .. "/offline_mail_live_probe.lua"))(bootstrap)
  end)
end, debug.traceback)
log("status=" .. tostring(ok) .. " " .. tostring(err))
