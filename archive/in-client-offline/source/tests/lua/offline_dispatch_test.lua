local root = arg[1]
local game = root .. "/outputs/game-source-134405"
package.path = root .. "/patches/lua/?.lua;" .. game .. "/?.lua;" .. package.path

dofile(game .. "/BaseDispatchTeam.lua")
dofile(game .. "/BaseDispatchReward.lua")
dofile(game .. "/BaseDispatchLevel.lua")
dofile(game .. "/BaseCard.lua")
dofile(game .. "/BaseItem.lua")
TableData = {GetConfig = function(id, tableName)
  return _G[tableName] and _G[tableName][id]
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
local function rejected(callback, text)
  local ok, err = pcall(callback)
  equal(ok, false, "operation must be rejected")
  if text and not tostring(err):find(text, 1, true) then
    error("unexpected error: " .. tostring(err))
  end
end

local cards = {}
local cardIds = {}
for index, job in ipairs({5, 4, 2, 1}) do
  local cardId
  for id, config in pairs(BaseCard) do
    if config.type == job then
      cardId = id
      break
    end
  end
  assert(cardId, "missing real card for job " .. tostring(job))
  cardIds[index] = cardId
  cards[index] = {
    cardUid = 418719183602224000 + index,
    uin = 54321001,
    cardId = cardId,
    level = 71,
    quality = 2,
    fashionId = BaseCard[cardId].fashion_id,
  }
end

local wrongJobCardId
for id, config in pairs(BaseCard) do
  if config.type == 5 and id ~= cardIds[1] then
    wrongJobCardId = id
    break
  end
end
assert(wrongJobCardId, "missing distinct real card for wrong-job test")
table.insert(cards, {
  cardUid = 418719183602224010,
  uin = 54321001,
  cardId = wrongJobCardId,
  level = 71,
  quality = 2,
  fashionId = BaseCard[wrongJobCardId].fashion_id,
})

local store = require("OfflineProfile").new_store("dispatch")
store.save({
  actor = {uin = 54321001, level = 21, exp = 210},
  cardList = clone(cards),
  items = {
    {itemUid = 1, uin = 54321001, itemId = 21000001, count = 12, expireStamp = 0},
    {itemUid = 2, uin = 54321001, itemId = 21000024, count = 12, expireStamp = 0},
  },
  nextItemUid = 100000,
})
local now = 1796650648
local function clock() return now end
local dispatch = require("OfflineDispatch").new(store, 1, clock)
dispatch.initialize_profile()
local initial = dispatch.handlers.GetDispatchInfoReq()
equal(initial.level, 1, "dispatch starts at level one")
equal(initial.exp, 0, "dispatch starts with zero experience")
equal(#initial.groups, 0, "no initial active dispatch")

rejected(function()
  dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001, cards = {cardIds[1]}, extraPos = 0}, {sequence = 1})
end, "4")
rejected(function()
  dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001,
    cards = {cardIds[1], cardIds[1], cardIds[2], cardIds[3]}, extraPos = 0}, {sequence = 2})
end, "重复")
rejected(function()
  dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001,
    cards = {cardIds[1], cardIds[2], cardIds[3], wrongJobCardId}, extraPos = 0}, {sequence = 3})
end, "职业")
rejected(function()
  dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075002, cards = cardIds, extraPos = 0}, {sequence = 4})
end, "等级")
rejected(function()
  dispatch.handlers.StartDispatchInfoReq({groupId = 70073302, rewardId = 70077001, cards = cardIds, extraPos = 0}, {sequence = 5})
end, "派遣等级")

local start = dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001,
  cards = cardIds, extraPos = 0}, {sequence = 10})
equal(start.groups[1].groupId, 70073301, "first dispatch group")
equal(start.groups[1].rewardId, 70075001, "real first reward")
equal(start.groups[1].overStamp, now + 240 * 60, "real four-hour completion time")
equal(start.groups[1].isExtra, false, "no extra cost by default")
equal(#start.groups[1].cards, 4, "four distinct real cards")
rejected(function()
  dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001, cards = cardIds, extraPos = 0}, {sequence = 11})
end, "进行中")
rejected(function()
  dispatch.handlers.RewardDispatchInfoReq({groupId = 70073301}, {sequence = 12})
end, "尚未完成")

now = now + 240 * 60
local completed = dispatch.handlers.RewardDispatchInfoReq({groupId = 70073301}, {sequence = 13})
equal(completed.drops[1].item.itemId, 21000022, "dispatch experience is returned")
equal(completed.drops[1].item.count, 50, "experience count")
equal(completed.drops[2].item.itemId, 21000025, "abyss coin is returned")
equal(completed.drops[2].item.count, 31, "abyss coin count")
equal(completed.level, 1, "first reward remains level one")
equal(completed.exp, 50, "experience is stored in dispatch fields")
equal(#completed.groups, 0, "claimed group is removed")
local itemCount = 0
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000022 then itemCount = itemCount + item.count end
end
equal(itemCount, 0, "dispatch experience is not a normal inventory item")
equal(store.load().actor.exp, 210, "dispatch experience does not change actor experience")
local foodUid
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000025 then
    equal(item.count, 31, "abyss coin is actually granted")
    foodUid = item.itemUid
  end
end
assert(foodUid, "missing abyss coin stack")
local claimRevision = store.revision()
local replay = dispatch.handlers.RewardDispatchInfoReq({groupId = 70073301}, {sequence = 13})
equal(replay.drops[2].item.uid, foodUid, "replay preserves the original item uid")
equal(store.revision(), claimRevision, "claim replay does not save again")
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000025 then equal(item.count, 31, "claim replay cannot double abyss coin") end
end

local extra = dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001,
  cards = cardIds, extraPos = 1}, {sequence = 14})
equal(extra.groups[1].isExtra, true, "extra reward is enabled")
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000001 then equal(item.count, 0, "extra opal cost is paid at dispatch") end
end
rejected(function()
  dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001, cards = cardIds, extraPos = 3}, {sequence = 15})
end, "额外")
local cancelled = dispatch.handlers.CancelDispatchInfoReq({groupId = 70073301}, {sequence = 16})
equal(cancelled.returnItem.itemId, 21000001, "cancel returns the selected extra cost")
equal(cancelled.returnItem.count, 12, "cancel returns the configured cost")
equal(#cancelled.groups, 0, "cancel removes the active group")
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000001 then equal(item.count, 12, "cancel restores the actual balance") end
end
equal(store.load().dispatch.exp, 50, "cancel grants no dispatch experience")
rejected(function() dispatch.handlers.CancelDispatchInfoReq({groupId = 70073301}, {sequence = 17}) end, "没有")

local extraToken = dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001,
  cards = cardIds, extraPos = 2}, {sequence = 18})
equal(extraToken.groups[1].isExtra, true, "token extra option")
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000024 then equal(item.count, 0, "dispatch token is consumed") end
end
local tokenCancel = dispatch.handlers.CancelDispatchInfoReq({groupId = 70073301}, {sequence = 19})
equal(tokenCancel.returnItem.itemId, 21000024, "token cost is returned on cancel")
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000024 then equal(item.count, 12, "token balance restored") end
end

dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001, cards = cardIds, extraPos = 0}, {sequence = 20})
now = now + 240 * 60
local second = dispatch.handlers.RewardDispatchInfoReq({groupId = 70073301}, {sequence = 21})
equal(second.exp, 100, "second completed dispatch adds experience")
local sequence = 22
for _ = 1, 8 do
  dispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001, cards = cardIds, extraPos = 0}, {sequence = sequence})
  sequence = sequence + 1
  now = now + 240 * 60
  dispatch.handlers.RewardDispatchInfoReq({groupId = 70073301}, {sequence = sequence})
  sequence = sequence + 1
end
local levelTwo = dispatch.handlers.GetDispatchInfoReq()
equal(levelTwo.level, 2, "dispatch level advances at the real threshold")
equal(levelTwo.exp, 0, "level-up consumes the threshold experience")
equal(levelTwo.groups[1], nil, "all claims remove completed groups")

local restarted = require("OfflineDispatch").new(store, 1, clock)
restarted.initialize_profile()
local restored = restarted.handlers.GetDispatchInfoReq()
equal(restored.level, 2, "restart preserves dispatch level")
equal(restored.exp, 0, "restart preserves level-up remainder")
restarted.handlers.RewardDispatchInfoReq({groupId = 70073301}, {sequence = 21})
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000025 then equal(item.count, 310, "restart cannot replay coin rewards") end
end

local extraProfile = store.load()
extraProfile.dispatch = {localSimulation = true, level = 1, exp = 0, groups = {}}
store.save(extraProfile)
local extraDispatch = require("OfflineDispatch").new(store, 2, clock)
extraDispatch.initialize_profile()
extraDispatch.handlers.StartDispatchInfoReq({groupId = 70073301, rewardId = 70075001,
  cards = cardIds, extraPos = 2}, {sequence = 50})
now = now + 240 * 60
local foodBeforeExtra
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000025 then foodBeforeExtra = item.count end
end
local extraClaim = extraDispatch.handlers.RewardDispatchInfoReq({groupId = 70073301}, {sequence = 51})
equal(#extraClaim.drops, 4, "extra dispatch returns both base and additional rewards")
equal(extraClaim.drops[3].item.itemId, 21000022, "additional dispatch experience")
equal(extraClaim.drops[3].item.count, 50, "additional experience count")
equal(extraClaim.drops[4].item.itemId, 21000025, "additional abyss coin")
equal(extraClaim.drops[4].item.count, 31, "additional abyss coin count")
equal(extraClaim.exp, 100, "extra dispatch doubles experience")
for _, item in ipairs(store.load().items) do
  if item.itemId == 21000024 then equal(item.count, 0, "extra token cost is not refunded on completion") end
  if item.itemId == 21000025 then equal(item.count, foodBeforeExtra + 62, "extra dispatch doubles abyss coin") end
end
equal(store.load().actor.exp, 210, "extra dispatch does not change actor experience")

print("OFFLINE_DISPATCH_LUA_OK")
