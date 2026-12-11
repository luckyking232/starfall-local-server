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
  OfflineBenefits = true,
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
    local function receipt(prefix)
      local key, session, sequence
      for candidate in pairs(offline.store.load().processed_transactions) do
        local savedSession, savedSequence = candidate:match("^" .. prefix .. ":(%d+):(%d+)$")
        if savedSession then
          assert(not key, "multiple receipts for " .. prefix)
          key, session, sequence = candidate, tonumber(savedSession), tonumber(savedSequence)
        end
      end
      assert(key, "missing receipt " .. prefix)
      return key, session, sequence
    end
    local before = offline.store.load()
    local revision = offline.store.revision()
    local items = Json.encode(before.items)
    local monthKey, monthSession, monthSequence = receipt("purchase:MonthCardDailyRewardReq")
    local giftKey, giftSession, giftSequence = receipt("purchase:GetGiftRewardReq")
    assert(monthSession == giftSession, "benefit sessions differ")
    local purchase = require("OfflinePurchase").new(offline.store, monthSession)
    purchase.initialize_profile()
    local daily = purchase.handlers.MonthCardDailyRewardReq({cardType = 1}, {sequence = monthSequence})
    local gift = purchase.handlers.GetGiftRewardReq({gitfId = 27000100, stepId = 0}, {sequence = giftSequence})
    local after = offline.store.load()
    local originalDaily = before.processed_transactions[monthKey].result
    local originalGift = before.processed_transactions[giftKey].result
    local expiryBefore, expiryAfter
    for _, item in ipairs(before.items) do
      if item.itemUid == originalDaily.reward[2].uid then expiryBefore = item.expireStamp end
    end
    for _, item in ipairs(after.items) do
      if item.itemUid == originalDaily.reward[2].uid then expiryAfter = item.expireStamp end
    end
    local giftInfo = purchase.handlers.GetGiftInfoReq({})
    local unchanged = revision == offline.store.revision() and items == Json.encode(after.items)
      and expiryBefore == expiryAfter and #after.localPurchase.gifts[27000100].rewards == 1
      and after.localPurchase.monthCardDay[1] == 31
    local dailyMatches = daily.reward[1].uid == originalDaily.reward[1].uid
      and daily.reward[2].uid == originalDaily.reward[2].uid and daily.monthCardReward[1] == true
    local giftMatches = gift.goods[1].item.uid == originalGift.goods[1].item.uid
      and gift.gifts[1].rewards[1] == 27100101 and #giftInfo.canRewards == 0
    local file = assert(io.open(path .. "/offline_benefits_replay.txt", "w"))
    file:write("profileUnchanged=" .. tostring(unchanged) .. "\n")
    file:write("dailyReceiptMatches=" .. tostring(dailyMatches) .. "\n")
    file:write("giftReceiptMatches=" .. tostring(giftMatches) .. "\n")
    file:write("monthKey=" .. monthKey .. "\ngiftKey=" .. giftKey .. "\n")
    file:write("revision=" .. tostring(revision) .. " expiry=" .. tostring(expiryAfter) .. "\n")
    file:close()
  end, debug.traceback)
  if not okReplay then
    local file = assert(io.open(path .. "/offline_benefits_replay.txt", "w"))
    file:write(tostring(errReplay))
    file:close()
    error(errReplay)
  end
end)
return result
