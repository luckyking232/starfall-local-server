local originalRequire = require
local root = CS.UnityEngine.Application.persistentDataPath .. "/StarfallOffline/lua/"
local modules = {
  OfflineBootstrap = true,
  OfflineProfile = true,
  OfflineJson = true,
  OfflineBattle = true,
  OfflineBattleFixture = true,
  OfflineArchive = true,
  OfflineTeam = true,
  OfflineGrowth = true,
  OfflineTime = true,
  OfflineEnergy = true,
  OfflineShop = true,
  OfflinePurchase = true,
  OfflineTasks = true,
  OfflineBadges = true,
  OfflineProgress = true,
  OfflineGacha = true,
  OfflineSupplies = true,
  OfflineGuild = true,
  OfflineExpedition = true,
  OfflineExploration = true,
  OfflineMail = true,
}

require = function(name)
  if not modules[name] then
    return originalRequire(name)
  end
  local path = root .. name .. ".lua"
  local file, openError = io.open(path, "rb")
  if not file then
    error("无法读取离线模块 " .. path .. "：" .. tostring(openError))
  end
  local source = file:read("a")
  file:close()
  local chunk, loadError = load(source, name)
  if not chunk then
    error("无法编译离线模块 " .. path .. "：" .. tostring(loadError))
  end
  return chunk()
end

CS.xasset.Assets.Updatable = false
CS.SDKManager.Instance.UseSDK = false
originalRequire("LoginMgr")
originalRequire("LoginData")
originalRequire("LoginService")
print("[Offline] 外置 Lua 加载完成，更新与 SDK 登录已关闭")
local marker = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_started.txt", "w")
if marker then
  marker:write("external loader active\n")
  marker:close()
end
local ok, result = xpcall(function()
  return require("OfflineBootstrap")
end, debug.traceback)
if not ok then
  local file = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_boot_error.txt", "w")
  if file then
    file:write(tostring(result))
    file:close()
  end
  error(result)
end
local offline = result
LeanTween.delayedCall(1, function()
  local path = CS.UnityEngine.Application.persistentDataPath
  local okReplay, errReplay = xpcall(function()
    local before = offline.store.load()
    local key, session, sequence
    for candidate in pairs(before.processed_transactions) do
      local savedSession, savedSequence = candidate:match("^purchase:PurchaseBuyReq:(%d+):(%d+)$")
      if savedSession then
        key, session, sequence = candidate, tonumber(savedSession), tonumber(savedSequence)
        break
      end
    end
    assert(key and before.processed_transactions[key], "original purchase receipt is missing")
    local revision = offline.store.revision()
    local items = Json.encode(before.items)
    local purchase = require("OfflinePurchase").new(offline.store, session)
    local response = purchase.handlers.PurchaseBuyReq({id = 25000201}, {sequence = sequence})
    local after = offline.store.load()
    local file = assert(io.open(path .. "/offline_purchase_replay.txt", "w"))
    file:write("profileUnchanged=" .. tostring(revision == offline.store.revision() and items == Json.encode(after.items)) .. "\n")
    local original = before.processed_transactions[key].result
    local matches = #response.reward == #original.reward
      and response.reward[1].uid == original.reward[1].uid
      and response.limitRecord[25000201] == original.limitRecord[25000201]
      and response.isBought == original.isBought
    file:write("receiptMatches=" .. tostring(matches) .. "\n")
    file:write("receiptKey=" .. key .. "\n")
    file:write("revision=" .. tostring(revision) .. " limit=" .. tostring(after.localPurchase.limitRecord[25000201]) .. "\n")
    file:close()
  end, debug.traceback)
  if not okReplay then
    local file = assert(io.open(path .. "/offline_purchase_replay.txt", "w"))
    file:write(tostring(errReplay))
    file:close()
    error(errReplay)
  end
end)
return result
