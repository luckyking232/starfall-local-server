local root = arg[1]
local game = root .. "/outputs/game-source-134405"
package.path = root .. "/patches/lua/?.lua;" .. game .. "/?.lua;" .. package.path

dofile(game .. "/BasePayProduct.lua")
dofile(game .. "/BaseItem.lua")
dofile(game .. "/BaseGift.lua")
dofile(game .. "/BaseGiftReward.lua")
TableData = {GetConfig = function(id, tableName)
  if tableName == "BasePayProduct" then return BasePayProduct[id] end
  if tableName == "BaseItem" then return BaseItem[id] end
  if tableName == "BaseGift" then return BaseGift[id] end
  if tableName == "BaseGiftReward" then return BaseGiftReward[id] end
  error("unexpected config " .. tostring(tableName))
end, GetTable = function(tableName)
  return _G[tableName]
end}

local files = {}
CS = {System = {IO = {
  Directory = {CreateDirectory = function() end},
  File = {
    Exists = function(path) return files[path] ~= nil end,
    ReadAllText = function(path)
      if files[path] == nil then error("missing file") end
      return files[path]
    end,
    WriteAllText = function(path, text) files[path] = text end,
    Copy = function(source, target) files[target] = files[source] end,
    Delete = function(path) files[path] = nil end,
  },
}}}
Application = {persistentDataPath = "/mem"}
Json = dofile(game .. "/Json.lua")

local function clone(value, seen)
  if type(value) ~= "table" then return value end
  seen = seen or {}
  if seen[value] then return seen[value] end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do result[clone(key, seen)] = clone(item, seen) end
  return result
end
local function equal(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
  end
end
local function balance(itemId)
  local profile = store.load()
  local total = 0
  for _, item in ipairs(profile.items) do
    if item.itemId == itemId then total = total + item.count end
  end
  return total
end
local function rejected(callback, text)
  local ok, err = pcall(callback)
  equal(ok, false, "operation must be rejected")
  if text and not tostring(err):find(text, 1, true) then
    error("unexpected error: " .. tostring(err))
  end
end

store = require("OfflineProfile").new_store("purchase")
-- Use the public demo UIN, gold and experience balance for this isolated test.
local syntheticUin = 9007199254742201
local startingBalance = {
  [21000001] = 120,
  [21000002] = 30,
  [21000003] = 10000,
  [21010001] = 50,
}
local startingItems = {}
for index, itemId in ipairs({21000001, 21000002, 21000003, 21010001}) do
  startingItems[index] = {
    itemUid = index, uin = syntheticUin, itemId = itemId,
    count = startingBalance[itemId], expireStamp = 0,
  }
end
store.save({
  actor = {uin = syntheticUin, level = 21},
  items = startingItems,
  nextItemUid = 100000,
})
local purchase = require("OfflinePurchase").new(store, 1)
purchase.initialize_profile()
local catalog = purchase.handlers.GetPurchaseProductsReq({productTypes = {3}, platformType = 1})
equal(#catalog.list, 10, "only the ten regular paid packs are listed")
equal(catalog.list[1].id, 25000201, "first regular pack")
equal(catalog.list[1].productType, 3, "real product type")
equal(catalog.list[1].shelfArea, 1, "real shelf area")
equal(catalog.list[1].endStamp, -1, "permanent local shelf")
for _, product in ipairs(catalog.list) do
  assert(product.id >= 25000201 and product.id <= 25000210, "historical activity product leaked into regular catalog")
end
equal(purchase.handlers.PurchaseGetReq({}).isBought, false, "no initial entitlement")

local result = purchase.handlers.PurchaseBuyReq({id = 25000201}, {sequence = 11})
equal(#result.reward, 3, "all configured items are returned")
equal(result.reward[1].tupleType, 1, "ordinary item tuple")
equal(result.reward[1].itemId, 21090002, "first configured reward")
equal(result.reward[1].count, 1, "first reward count")
equal(result.reward[2].count, 20000, "coin count")
equal(result.limitRecord[25000201], 1, "purchase limit persisted")
equal(result.isBought, true, "local first gift entitlement")
equal(balance(21090002), 1, "special item really granted")
equal(balance(21000003), startingBalance[21000003] + 20000, "coins really granted")
equal(balance(21010001), startingBalance[21010001] + 20000, "growth item really granted")
equal(balance(21000001), startingBalance[21000001], "opal unchanged by first pack")
equal(balance(21000002), startingBalance[21000002], "source crystal unchanged by first pack")

local revision = store.revision()
local replay = purchase.handlers.PurchaseBuyReq({id = 25000201}, {sequence = 11})
equal(store.revision(), revision, "same request replay does not save again")
equal(replay.reward[1].uid, result.reward[1].uid, "receipt preserves original uid")
equal(balance(21000003), startingBalance[21000003] + 20000, "replay cannot grant coins twice")
rejected(function() purchase.handlers.PurchaseBuyReq({id = 25000201}, {sequence = 12}) end, "限购")
equal(balance(21000003), startingBalance[21000003] + 20000, "new request cannot exceed purchase limit")

local restarted = require("OfflinePurchase").new(store, 1)
restarted.initialize_profile()
local restored = restarted.handlers.PurchaseGetReq({})
equal(restored.limitRecord[25000201], 1, "restart restores purchase record")
equal(restored.isBought, true, "restart restores local entitlement")
equal(restarted.handlers.PurchaseBuyReq({id = 25000201}, {sequence = 11}).reward[1].uid,
  result.reward[1].uid, "restart replay returns the original receipt")
equal(balance(21000003), startingBalance[21000003] + 20000, "restart cannot duplicate rewards")

local second = restarted.handlers.PurchaseBuyReq({id = 25000202}, {sequence = 13})
equal(balance(21000002), startingBalance[21000002] + 5, "paid product diamond is granted from real config")
equal(balance(21000003), startingBalance[21000003] + 170000, "second pack coin reward")
equal(balance(21090004), 1, "second pack special item")
equal(#second.reward, 3, "diamond is included in returned rewards")
local revisionBeforeRejections = store.revision()
rejected(function() restarted.handlers.PurchaseBuyReq({id = 25000675}, {sequence = 14}) end, "常驻")
rejected(function() restarted.handlers.PurchaseBuyReq({id = 25000203}, {}) end, "sequence")
equal(store.revision(), revisionBeforeRejections, "rejected operations do not write a receipt")
rejected(function() restarted.handlers.CreatePayOrderReq({productBaseId = 25000201}, {sequence = 15}) end,
  "真实支付已禁用")
equal(store.load().payOrders, nil, "no online payment order is created")

local uis = {Main = {GiftTips1 = {GiftBuyPrice = {
  c1Ctr = {selectedIndex = 0},
  GiftBuyPrice3 = {NumberTxt = {text = ""}},
}}}}
local ui = uis
local contentPane
local productData = BasePayProduct[25000201]
local giftData
local productInfo
package.preload["ShopGiftTipsWindow"] = function()
  return {UpdateInfo = function()
    return uis, contentPane, productData, giftData, productInfo
  end}
end
package.loaded["ShopGiftTipsWindow"] = nil
local window = require("ShopGiftTipsWindow")
window.UpdateInfo()
equal(ui.Main.GiftTips1.GiftBuyPrice.c1Ctr.selectedIndex, 2, "original price panel selects local free display")
equal(ui.Main.GiftTips1.GiftBuyPrice.GiftBuyPrice3.NumberTxt.text, "本地免费", "local free label is visible")

SDKManager = {UseSDK = false}
ShopService = {}
ShopService.CreatePayOrderReq = function() error("online order path must not be called") end
ShopService.PurchaseBuyReq = function(id, callback)
  local response = restarted.handlers.PurchaseBuyReq({id = id}, {sequence = 16})
  callback(response)
end
local callbackResult
dofile(game .. "/ShopMgr.lua")
ShopMgr.BuyProduct(25000203, function(response) callbackResult = response end)
equal(callbackResult.reward[1].itemId, 21100004, "original ShopMgr path uses local purchase handler")
equal(balance(21100004), 10, "original ShopMgr path grants configured gacha tickets")
equal(store.load().payOrders, nil, "original ShopMgr path never creates an online order")

local now = os.time()
local function clock() return now end
local benefits = require("OfflinePurchase").new(store, 2, clock)
benefits.initialize_profile()
local gifts = benefits.handlers.GetGiftInfoReq({})
equal(gifts.gifts[1].giftId, 27000100, "paid entitlement restores first gift state")
equal(gifts.canRewards[1], 27100101, "first gift day one is available")
local growthBeforeFirst = balance(21010001)
local first = benefits.handlers.GetGiftRewardReq({gitfId = 27000100, stepId = 0}, {sequence = 20})
equal(first.goods[1].item.itemId, 21090001, "first gift reward uses original drop tuple")
equal(first.goods[1].item.count, 1, "first gift special item")
equal(balance(21090001), 1, "first gift item is really granted")
equal(balance(21010001), growthBeforeFirst + 5000, "first gift growth item reward")
equal(first.gifts[1].rewards[1], 27100101, "first gift claimed step persisted")
equal(#first.canRewards, 0, "next gift step waits for the next day")
local firstRevision = store.revision()
benefits.handlers.GetGiftRewardReq({gitfId = 27000100, stepId = 0}, {sequence = 20})
equal(store.revision(), firstRevision, "gift replay does not save again")
equal(balance(21090001), 1, "gift replay cannot duplicate special items")
rejected(function() benefits.handlers.GetGiftRewardReq({gitfId = 27000100, stepId = 0}, {sequence = 21}) end,
  "没有可领取")

now = now + 86400
local secondDay = benefits.handlers.GetGiftInfoReq({})
equal(secondDay.canRewards[1], 27100102, "second gift step opens after daily reset")
benefits.handlers.GetGiftRewardReq({gitfId = 27000100, stepId = 0}, {sequence = 22})
equal(balance(21100004), 11, "second gift ticket is granted")
now = now + 86400
local third = benefits.handlers.GetGiftRewardReq({gitfId = 27000100, stepId = 0}, {sequence = 23})
equal(third.gifts[1].rewards[3], 27100103, "all first gift steps are persisted")
equal(#third.canRewards, 0, "first gift is complete")
equal(balance(21100004), 13, "third gift grants two tickets")
equal(balance(21010104), 20, "third gift grants twenty experience items")
rejected(function() benefits.handlers.GetGiftRewardReq({gitfId = 999, stepId = 0}, {sequence = 24}) end,
  "首充")

local monthCatalog = benefits.handlers.GetPurchaseProductsReq({productTypes = {2}})
equal(#monthCatalog.list, 1, "month card is listed separately")
equal(monthCatalog.list[1].id, 25000101, "real month card product")
equal(monthCatalog.list[1].productType, 2, "real month card product type")
equal(monthCatalog.list[1].shelfArea, 2, "real month card shelf")
local sourceBeforeMonth = balance(21000002)
local month = benefits.handlers.PurchaseBuyReq({id = 25000101}, {sequence = 25})
equal(month.monthCardDay[1], 31, "month card grants the documented 31 days")
equal(month.reward[1].itemId, 21000002, "month card immediately grants source crystal")
equal(month.reward[1].count, 6, "month card immediate crystal count")
equal(balance(21000002), sourceBeforeMonth + 6, "month card immediate crystal is persisted")
equal(month.limitRecord[25000101], 1, "month card purchase is recorded locally")
equal(store.load().payOrders, nil, "month card does not create an online order")

local opalBeforeDaily = balance(21000001)
local daily = benefits.handlers.MonthCardDailyRewardReq({cardType = 1}, {sequence = 26})
equal(daily.reward[1].itemId, 21000001, "daily opal is returned")
equal(daily.reward[1].count, 150, "daily opal count")
equal(daily.reward[2].itemId, 21110003, "daily second item")
equal(daily.reward[2].count, 2, "daily second item count")
equal(daily.monthCardReward[1], true, "daily claim is marked for today")
equal(balance(21000001), opalBeforeDaily + 150, "daily opal is really granted")
equal(balance(21110003), 2, "daily second item is really granted")
local foundLimitedItem = false
for _, item in ipairs(store.load().items) do
  if item.itemUid == daily.reward[2].uid then
    foundLimitedItem = true
    equal(item.expireStamp, now + 7 * 86400, "new daily item uses the configured seven-day expiry")
  end
end
assert(foundLimitedItem, "daily limited item has a persisted stack")
local dailyRevision = store.revision()
benefits.handlers.MonthCardDailyRewardReq({cardType = 1}, {sequence = 26})
equal(store.revision(), dailyRevision, "daily replay does not save again")
equal(balance(21000001), opalBeforeDaily + 150, "daily replay does not duplicate opal")
rejected(function() benefits.handlers.MonthCardDailyRewardReq({cardType = 1}, {sequence = 27}) end, "今日")

now = now + 86400
local nextDay = benefits.handlers.PurchaseGetReq({})
equal(nextDay.monthCardDay[1], 30, "month card remaining days follow the daily reset")
equal(nextDay.monthCardReward[1], false, "next day daily reward becomes available")
benefits.handlers.MonthCardDailyRewardReq({cardType = 1}, {sequence = 28})
equal(balance(21000001), opalBeforeDaily + 300, "next day daily reward is granted once")
local extended = benefits.handlers.PurchaseBuyReq({id = 25000101}, {sequence = 29})
equal(extended.monthCardDay[1], 61, "month card renewal adds another 31 days")
local profileAtLimit = store.load()
profileAtLimit.localPurchase.monthCardUntil[1] = math.floor((now + 10800) / 86400) + 62
store.save(profileAtLimit)
local atLimit = benefits.handlers.PurchaseBuyReq({id = 25000101}, {sequence = 30})
equal(atLimit.monthCardDay[1], 93, "renewal at the configured threshold adds 31 days")
rejected(function() benefits.handlers.PurchaseBuyReq({id = 25000101}, {sequence = 31}) end, "续购")

local restoredBenefits = require("OfflinePurchase").new(store, 2, clock)
restoredBenefits.initialize_profile()
local restoredGifts = restoredBenefits.handlers.GetGiftInfoReq({})
equal(#restoredGifts.gifts[1].rewards, 3, "restart preserves all first gift rewards")
equal(#restoredGifts.canRewards, 0, "restart cannot issue first gift again")
equal(restoredBenefits.handlers.PurchaseGetReq({}).monthCardDay[1], 93, "restart preserves month card duration")
productData = BasePayProduct[25000101]
ui.Main.GiftTips1.GiftBuyPrice.c1Ctr.selectedIndex = 0
window.UpdateInfo()
equal(ui.Main.GiftTips1.GiftBuyPrice.c1Ctr.selectedIndex, 2, "month card uses local free display")
equal(ui.Main.GiftTips1.GiftBuyPrice.GiftBuyPrice3.NumberTxt.text, "本地免费", "month card free label")

local opalBeforeFree = balance(21000001)
local free = restoredBenefits.handlers.BuyGiftReq({giftId = 27000502}, {sequence = 32})
equal(free.goods[1].item.itemId, 21000001, "daily free gift grants opal")
equal(free.goods[1].item.count, 20, "daily free gift uses configured count")
equal(balance(21000001), opalBeforeFree + 20, "daily free gift is really granted")
for id, gift in pairs(store.load().localPurchase.gifts) do
  print("stored-gift", id, gift.lastClaimDay, math.floor((now + 10800) / 86400), type(id))
end
dofile(game .. "/ShopData.lua")
ShopWindow = dofile(game .. "/ShopWindow.lua")
ShopData.SaveGiftInfo(free.gifts)
for _, gift in ipairs(free.gifts) do print("response-gift", gift.giftId, gift.boughtNum) end
print("cached-daily", ShopData.GetGiftInfoById(27000502))
for group, gift in pairs(ShopWindow.GetClientGift(2)) do print("client-group", group, gift.id) end
equal(ShopWindow.GetClientGift(2)[203], nil, "claimed daily gift leaves the original shop list")
local freeRevision = store.revision()
restoredBenefits.handlers.BuyGiftReq({giftId = 27000502}, {sequence = 32})
equal(store.revision(), freeRevision, "daily free gift replay does not save again")
equal(balance(21000001), opalBeforeFree + 20, "daily free gift replay cannot double opal")
rejected(function() restoredBenefits.handlers.BuyGiftReq({giftId = 27000502}, {sequence = 33}) end, "今日")

now = now + 86400
local nextFreeDay = restoredBenefits.handlers.GetGiftInfoReq({})
equal(ShopWindow.GetClientGift(2)[203].id, 27000502, "daily free gift returns after the daily reset")
restoredBenefits.handlers.BuyGiftReq({giftId = 27000502}, {sequence = 34})
equal(balance(21000001), opalBeforeFree + 40, "daily free gift can be claimed once on the next day")
local growthBeforeFreePack = balance(21010001)
local opalBeforeFreePack = balance(21000001)
local freePack = restoredBenefits.handlers.BuyGiftReq({giftId = 27000301}, {sequence = 35})
equal(freePack.goods[1].item.itemId, 21000001, "zero-cost pack grants its configured opal")
equal(freePack.goods[1].item.count, 120, "zero-cost pack opal count")
equal(balance(21000001), opalBeforeFreePack + 120, "zero-cost pack opal is granted")
equal(balance(21010001), growthBeforeFreePack + 5000, "zero-cost pack growth items are granted")
equal(ShopWindow.GetClientGift(1)[201].id, 27000302, "next pack in the original group is unlocked")
rejected(function() restoredBenefits.handlers.BuyGiftReq({giftId = 27000303}, {sequence = 36}) end, "前置")
rejected(function() restoredBenefits.handlers.BuyGiftReq({giftId = 27000301}, {sequence = 37}) end, "已领取")

print("OFFLINE_PURCHASE_LUA_OK")
