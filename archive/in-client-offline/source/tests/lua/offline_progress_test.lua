local root = arg[1]
package.path = root .. "/patches/lua/?.lua;" .. package.path

local function clone(value)
  if type(value) ~= "table" then return value end
  local result = {}
  for key, item in pairs(value) do result[key] = clone(item) end
  return result
end

local profile = {
  actor = {uin = 10001, level = 21},
  transactionSession = 1,
  items = {{itemUid = 42, itemId = 21010001, count = 1000}},
  cardList = {{cardId = 10000118, level = 3, quality = 1, skill2Level = {}}},
  shopList = {{typeId = 1, goods = {{gridId = 23010103, goodsId = 23110103}}}},
  energyRecover = 2,
}
local store = {revision = 0}
function store.load() return clone(profile) end
function store.save(value)
  profile = clone(value)
  store.revision = store.revision + 1
end

local events = {}
local tasks = {}
function tasks.record_event(condition, itemId, count)
  table.insert(events, {condition = condition, itemId = itemId, count = count})
  return {supported = true}
end

local configs = {
  BaseCard = {[10000118] = {grow_cost_model_id = 40003001}},
  BaseCardLevelUpCost = {[40003001002] = {cost_money = 1}},
  BaseCardQualityUp = {[10000118000] = {cost = {"1:21000003:3000", "1:21030501:2"}}},
  BaseSkillLevelUp = {[41011118002] = {cost = {"1:21040001:1"}}},
  BaseShopPool = {[23110103] = {sell_price = "1:21000201:15"}},
  BaseStage = {[50110102] = {cost = {"1:21000004:5"}}},
  BaseBuyTime = {
    [1] = {type = 1, start = 1, finish = 1, cost = {"1:21000001:60"}},
    [2] = {type = 1, start = 2, finish = 2, cost = {"1:21000001:80"}},
  },
}
TableData = {}
function TableData.GetConfig(id, tableName)
  return configs[tableName] and configs[tableName][id] or nil
end
function TableData.GetTable(tableName) return configs[tableName] end

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end
local function assertEvent(index, itemId, count)
  assertEqual(events[index].condition, 400, "event condition " .. index)
  assertEqual(events[index].itemId, itemId, "event item " .. index)
  assertEqual(events[index].count, count, "event count " .. index)
end

local progress = require("OfflineProgress").new(store, tasks)
local sequence = 1
local applied = progress.record("LevelupCardReq", {cardId = 10000118, itemUid2Count = {[42] = 110}}, {}, {sequence = sequence})
assertEqual(applied, true, "level-up event applied")
assertEqual(#events, 2, "level-up emits item and gold")
assertEvent(1, 21010001, 110)
assertEvent(2, 21000003, 110)
assertEqual(profile.progressEvents["LevelupCardReq:1:1"], true, "event receipt persisted")

local replay = progress.record("LevelupCardReq", {cardId = 10000118, itemUid2Count = {[42] = 110}}, {}, {sequence = sequence})
assertEqual(replay, false, "same sequence cannot advance twice")
assertEqual(#events, 2, "replay keeps event count")

profile.transactionSession = 2
assertEqual(progress.record("LevelupCardReq", {cardId = 10000118, itemUid2Count = {[42] = 110}}, {}, {sequence = sequence}), true, "new session can perform a real new upgrade")
assertEqual(#events, 4, "new session records actual new costs")
assertEvent(3, 21010001, 110)
assertEvent(4, 21000003, 110)

assertEqual(progress.record("QualityUpCardReq", {cardId = 10000118}, {}, {sequence = 2}), true, "quality costs mapped")
assertEvent(5, 21000003, 3000)
assertEvent(6, 21030501, 2)

assertEqual(progress.record("LevelupCardSkillReq", {cardId = 10000118, skillId = 41011118}, {updateInfo = {skill2Level = {[41011118] = 2}}}, {sequence = 3}), true, "skill costs mapped")
assertEvent(7, 21040001, 1)

assertEqual(progress.record("BuyShopGoodsReq", {gridId = 23010103, num = 2}, {}, {sequence = 4}), true, "shop cost mapped")
assertEvent(8, 21000201, 30)

assertEqual(progress.record("PrepareBattleReq", {stageId = 50110102}, {}, {sequence = 5}), true, "battle stamina mapped")
assertEvent(9, 21000004, 5)

assertEqual(progress.record("BuyCountResourceReq", {timesType = 1, count = 2}, {}, {sequence = 6}), true, "energy purchase mapped")
assertEvent(10, 21000001, 140)

local restarted = require("OfflineProgress").new(store, tasks)
assertEqual(restarted.record("PrepareBattleReq", {stageId = 50110102}, {}, {sequence = 5}), false, "receipt survives restart")
assertEqual(#events, 10, "restart does not duplicate progress")
assertEqual(progress.record("HeartBeatReq", {}, {}, {sequence = 7}), false, "read-only request has no consumption")
assertEqual(#events, 10, "read-only request has no event")

print("OFFLINE_PROGRESS_LUA_OK")
