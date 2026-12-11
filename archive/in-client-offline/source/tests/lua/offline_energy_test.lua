local root = arg[1]
package.path = root .. "/patches/lua/?.lua;" .. package.path

local files = {}
local directories = {}
local function clone(value, seen)
  if type(value) ~= "table" then return value end
  seen = seen or {}
  if seen[value] then return seen[value] end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do result[clone(key, seen)] = clone(item, seen) end
  return result
end

Json = dofile(root .. "/outputs/game-source-134405/Json.lua")

CS = {
  System = {
    IO = {
      Directory = {
        CreateDirectory = function(path) directories[path] = true end,
        Exists = function(path) return directories[path] == true end,
      },
      File = {
        Exists = function(path) return files[path] ~= nil end,
        ReadAllText = function(path)
          if files[path] == nil then error("missing file") end
          return files[path]
        end,
        WriteAllText = function(path, text) files[path] = text end,
        Copy = function(source, target, overwrite)
          if files[target] ~= nil and not overwrite then error("target exists") end
          files[target] = files[source]
        end,
        Delete = function(path) files[path] = nil end,
      },
    },
  },
}
Application = {persistentDataPath = "/mem"}

-- 与真实 GlobalConst.lua 一致
COMMON_ITEM_ID = {
  GAME_COIN = 21000003,
  BIND_DIAMOND = 21000001,
  RECHARGE_DIAMOND = 21000002,
  ENERGY = 21000004,
}

local COIN = 21000003
local DIAMOND = 21000001
local ENERGY = 21000004
local POTION_30 = 21110001
local POTION_120 = 21110002
local POTION_300 = 21110006
local FAKE_VIEW = 21119999
local UID_BIG = 9007199254740993
local UID_BIG2 = 9007199254740995

-- 最小合成 TableData：数值与真实 BaseFixed/BasePlayerLevelUp/BaseBuyTime/BaseItem 一致
local baseFixed = {
  [70010002] = {id = 70010002, int_value = 360},
  [70010003] = {id = 70010003, int_value = 1650},
}

local basePlayerLevelUp = {
  [1] = {id = 1, max_energy = 80},
  [20] = {id = 20, max_energy = 180},
  [21] = {id = 21, max_energy = 184},
  [60] = {id = 60, max_energy = 240},
}

local baseBuyTime = {
  [70030001] = {id = 70030001, type = 1, start = 1, finish = 1, cost = {"1:21000001:60"}, reward = {"1:21000004:100"}},
  [70030002] = {id = 70030002, type = 1, start = 2, finish = 2, cost = {"1:21000001:80"}, reward = {"1:21000004:100"}},
  [70030003] = {id = 70030003, type = 1, start = 3, finish = 3, cost = {"1:21000001:100"}, reward = {"1:21000004:100"}},
  [70030004] = {id = 70030004, type = 1, start = 4, finish = 4, cost = {"1:21000001:120"}, reward = {"1:21000004:100"}},
  [70030005] = {id = 70030005, type = 1, start = 5, finish = 5, cost = {"1:21000001:140"}, reward = {"1:21000004:100"}},
  [70030006] = {id = 70030006, type = 1, start = 6, finish = 6, cost = {"1:21000001:160"}, reward = {"1:21000004:100"}},
  [70030007] = {id = 70030007, type = 1, start = 7, finish = 7, cost = {"1:21000001:180"}, reward = {"1:21000004:100"}},
  [70030008] = {id = 70030008, type = 1, start = 8, finish = 8, cost = {"1:21000001:200"}, reward = {"1:21000004:100"}},
  [70030101] = {id = 70030101, type = 2, start = 1, finish = 1, cost = {"1:21000001:10"}},
}

local baseItem = {
  [COIN] = {id = COIN, type = 3},
  [DIAMOND] = {id = DIAMOND, type = 1},
  [ENERGY] = {id = ENERGY, type = 4},
  [POTION_30] = {id = POTION_30, type = 201, view_item = {"1:21000004:30"}},
  [POTION_120] = {id = POTION_120, type = 201, view_item = {"1:21000004:120"}},
  [POTION_300] = {id = POTION_300, type = 201, view_item = {"1:21000004:300"}},
  [FAKE_VIEW] = {id = FAKE_VIEW, type = 201, view_item = {"1:21000003:100"}},
}

local configTables = {
  BaseFixed = baseFixed,
  BasePlayerLevelUp = basePlayerLevelUp,
  BaseBuyTime = baseBuyTime,
  BaseItem = baseItem,
}

TableData = {
  GetConfig = function(id, tableName)
    local configTable = configTables[tableName]
    if not configTable then return nil end
    return configTable[id]
  end,
  GetTable = function(tableName)
    return configTables[tableName]
  end,
}

local profileModule = require("OfflineProfile")
local timeModule = require("OfflineTime")
local energyModule = require("OfflineEnergy")

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

local function assertTrue(value, message)
  if not value then
    error(message or "assertion failed")
  end
end

local function serialize(value)
  if type(value) ~= "table" then
    return tostring(value)
  end
  local keys = {}
  for key in pairs(value) do table.insert(keys, key) end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, key in ipairs(keys) do
    table.insert(parts, tostring(key) .. "=" .. serialize(value[key]))
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

-- 2024-01-01 05:00:00 UTC+8（= 2023-12-31T21:00:00Z）
local START = 1704056400
local now = START
local function clock() return now end
local function resetClock() now = START end

local function defaultItems()
  return {
    {itemUid = 6001, uin = 10001, itemId = DIAMOND, count = 100, expireStamp = 0},
    {itemUid = 6007, uin = 10001, itemId = DIAMOND, count = 900, expireStamp = 0},
    {itemUid = 6002, uin = 10001, itemId = ENERGY, count = 100, expireStamp = 0},
    {itemUid = 6003, uin = 10001, itemId = POTION_30, count = 5, expireStamp = 0},
    {itemUid = 6004, uin = 10001, itemId = POTION_120, count = 2, expireStamp = 0},
    {itemUid = UID_BIG, uin = 10001, itemId = POTION_300, count = 1, expireStamp = 0},
    {itemUid = UID_BIG2, uin = 10001, itemId = POTION_120, count = 1, expireStamp = 0},
    {itemUid = 6005, uin = 10001, itemId = COIN, count = 50, expireStamp = 0},
    {itemUid = 6006, uin = 10001, itemId = FAKE_VIEW, count = 3, expireStamp = 0},
  }
end

local function itemsWithEnergy(count)
  local items = defaultItems()
  items[3].count = count
  return items
end

local function itemsWithoutEnergy()
  local items = defaultItems()
  table.remove(items, 3)
  return items
end

local function newHarness(slot, options)
  options = options or {}
  resetClock()
  local store = profileModule.new_store(slot)
  store.save({
    actor = {uin = 10001, name = "单机玩家", level = options.level or 21, exp = 0},
    items = options.items or defaultItems(),
    cardList = {},
    badges = {},
    teams = {},
    sceneInfos = {},
  })
  return store, energyModule.new(store, options.session, clock)
end

local function expectRejected(store, fn, message)
  local revisionBefore = store.revision()
  local snapshotBefore = serialize(store.load())
  local ok, err = pcall(fn)
  assertEqual(ok, false, message .. "（应被拒绝）")
  assertEqual(type(err), "string", message .. "（应返回错误文本）")
  assertEqual(store.revision(), revisionBefore, message .. "（存档版本不得变化）")
  assertEqual(serialize(store.load()), snapshotBefore, message .. "（存档内容不得变化）")
  return err
end

local function itemCountByUid(profile, uid)
  for _, item in ipairs(profile.items or {}) do
    if tostring(item.itemUid) == tostring(uid) then return item.count end
  end
  return nil
end

local function itemCountById(profile, itemId)
  local total = 0
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then total = total + (item.count or 0) end
  end
  return total
end

-- ============ OfflineTime：纯本地 UTC+8 05:00 日界 ============
assertEqual(type(timeModule.next_daily_reset), "function", "OfflineTime.next_daily_reset 存在")
assertEqual(type(timeModule.day_key), "function", "OfflineTime.day_key 存在")
assertEqual(timeModule.next_daily_reset(1704056399), 1704056400, "05:00 前一秒取当天 05:00")
assertEqual(timeModule.next_daily_reset(1704056400), 1704142800, "刚好 05:00 取翌日")
assertEqual(timeModule.next_daily_reset(1704056401), 1704142800, "05:00 后一秒取翌日")
assertEqual(timeModule.next_daily_reset(1704067200), 1704142800, "UTC 00:00（+8 08:00）取翌日 05:00")
assertEqual(timeModule.next_daily_reset(1704142799), 1704142800, "翌日 05:00 前一秒")
assertEqual(timeModule.next_daily_reset(1704142800), 1704229200, "翌日 05:00 整再取后一日")
assertEqual(timeModule.next_daily_reset(1709240399), 1709240400, "跨月：2024-03-01 04:59:59+8 取当天 05:00")
assertEqual(timeModule.day_key(1704056400), "2024-01-01", "日界当天 05:00 属于新一天")
assertEqual(timeModule.day_key(1704056399), "2023-12-31", "05:00 前一秒属于前一天")
assertEqual(timeModule.day_key(1704142799), "2024-01-01", "翌日 05:00 前仍属当天")
assertEqual(timeModule.day_key(1704142800), "2024-01-02", "翌日 05:00 起进入新一天")
assertEqual(timeModule.day_key(1709240399), "2024-02-29", "闰年 2 月 29 日")
assertEqual(timeModule.day_key(1709240400), "2024-03-01", "跨月日界")
do
  local ok = pcall(function() return timeModule.next_daily_reset(nil) end)
  assertEqual(ok, false, "next_daily_reset 拒绝 nil")
  ok = pcall(function() return timeModule.next_daily_reset("x") end)
  assertEqual(ok, false, "next_daily_reset 拒绝非数值")
  ok = pcall(function() return timeModule.day_key("x") end)
  assertEqual(ok, false, "day_key 拒绝非数值")
end

-- ============ 模块形状 ============
assertEqual(type(energyModule.new), "function", "OfflineEnergy.new 存在")
do
  local _, probe = newHarness("energy-probe")
  local names = {}
  for name in pairs(probe.handlers) do table.insert(names, name) end
  table.sort(names)
  assertEqual(serialize(names), serialize({"BuyCountResourceReq", "ExchangeEnergyReq", "GetEnergyRecoverInfoReq"}), "handlers 恰好三个体力请求")
  assertEqual(type(probe.sync_time), "function", "sync_time 存在")
end
do
  local ok = pcall(function() return energyModule.new(nil) end)
  assertEqual(ok, false, "缺 store 拒绝")
  local storeX = profileModule.new_store("energy-noprofile")
  local energyX = energyModule.new(storeX, nil, clock)
  local okQuery, errQuery = pcall(function() return energyX.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1}) end)
  assertEqual(okQuery, false, "无归档查询明确报错而不是伪造")
  assertTrue(tostring(errQuery):find("存档") ~= nil, "错误需指明存档：" .. tostring(errQuery))
end

-- ============ 场景 1：满上限不恢复；首次同步记录日界，同天重复查询不写存档 ============
do
  local storeA, energyA = newHarness("energy-full", {items = itemsWithEnergy(184)})
  local revision0 = storeA.revision()
  local rspA = energyA.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1})
  local info = rspA.info
  assertEqual(info.curEnergy, 184, "满体力 curEnergy")
  assertEqual(info.energyRecoverLimit, 184, "energyRecoverLimit 取 BasePlayerLevelUp[21].max_energy")
  assertEqual(info.curBuyTimes, 0, "无归档购买次数从 0 开始")
  assertEqual(info.maxBuyTimes, 8, "maxBuyTimes 取 BaseBuyTime type=1 行数上限")
  assertEqual(info.nextRecoverStamp, 0, "满体力无下次恢复")
  assertEqual(info.recoverDoneStamp, 0, "无恢复历史时 recoverDoneStamp 为 0 不伪造")
  local allowed = {
    curEnergy = true, energyRecoverLimit = true, curBuyTimes = true,
    maxBuyTimes = true, nextRecoverStamp = true, recoverDoneStamp = true,
  }
  for key in pairs(info) do
    assertTrue(allowed[key], "info 出现协议外字段：" .. tostring(key))
  end
  assertEqual(storeA.revision(), revision0 + 1, "首次同步仅落盘日界一次")
  local profileA = storeA.load()
  assertEqual(profileA.energyRecoverDay, "2024-01-01", "首次同步记录当天日界")
  assertEqual(profileA.energyRecover, nil, "首次同步不动购买次数")
  assertEqual(profileA.energyState, nil, "满体力不建恢复状态")
  assertEqual(profileA.itemsDirty, nil, "体力未变化不置 itemsDirty")
  local revision1 = storeA.revision()
  now = now + 3600
  local rspA2 = energyA.handlers.GetEnergyRecoverInfoReq({}, {sequence = 2})
  assertEqual(rspA2.info.curEnergy, 184, "同天满体力不额外恢复")
  assertEqual(storeA.revision(), revision1, "同天重复查询不写存档")
  now = now + 10 * 86400
  local rspA3 = energyA.handlers.GetEnergyRecoverInfoReq({}, {sequence = 3})
  assertEqual(rspA3.info.curEnergy, 184, "满体力长时间离线不额外恢复")
  assertEqual(rspA3.info.nextRecoverStamp, 0, "满体力长时间离线仍无下次恢复")
  assertEqual(storeA.revision(), revision1 + 1, "跨天仅日界推进落盘一次")
  local profileA2 = storeA.load()
  assertEqual(profileA2.energyRecoverDay, timeModule.day_key(now), "跨天日界推进")
  assertEqual(profileA2.energyRecover, nil, "无购买记录时跨天不伪造次数")
  assertEqual(profileA2.itemsDirty, nil, "跨天仍不置 itemsDirty")
  local revision2 = storeA.revision()
  energyA.handlers.GetEnergyRecoverInfoReq({}, {sequence = 4})
  assertEqual(storeA.revision(), revision2, "跨天后同天重复查询仍不写存档")
end

-- ============ 场景 2：首次同步从当前时刻开始，不伪造线上历史 ============
do
  local storeB, energyB = newHarness("energy-init")
  local revision0 = storeB.revision()
  local info = energyB.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1}).info
  assertEqual(info.curEnergy, 100, "首次查询不补发历史体力")
  assertEqual(info.nextRecoverStamp, START + 360, "首次同步 nextRecoverStamp = now + BaseFixed[70010002]")
  assertEqual(info.recoverDoneStamp, START + 360 * 84, "recoverDoneStamp = 下一点 + 剩余 83 点")
  assertEqual(storeB.revision(), revision0 + 1, "初始化恢复状态保存一次")
  local profile = storeB.load()
  assertEqual(profile.itemsDirty, nil, "仅初始化状态不置 itemsDirty")
  assertEqual(profile.energyState.lastSettleStamp, START, "落盘 lastSettleStamp")
  assertEqual(profile.energyState.nextRecoverStamp, START + 360, "落盘 nextRecoverStamp")
  local revision1 = storeB.revision()
  local again = energyB.handlers.GetEnergyRecoverInfoReq({}, {sequence = 2}).info
  assertEqual(again.nextRecoverStamp, START + 360, "无变化时 nextRecoverStamp 不漂移")
  assertEqual(storeB.revision(), revision1, "无变化查询不重复写存档")
end

-- ============ 场景 3：跨间隔恢复与余数保留 ============
do
  local storeC, energyC = newHarness("energy-tick")
  energyC.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1})
  now = now + 360 * 3 + 100
  local revision0 = storeC.revision()
  local info = energyC.sync_time()
  assertEqual(info.curEnergy, 103, "跨 3 个间隔恢复 3 点")
  assertEqual(info.nextRecoverStamp, START + 360 * 4, "余数时间保留：下一点仍是第 4 个间隔")
  assertEqual(info.recoverDoneStamp, START + 360 * 84, "恢复中 recoverDoneStamp 不变")
  assertEqual(storeC.revision(), revision0 + 1, "恢复落盘一次")
  local profile = storeC.load()
  assertEqual(profile.itemsDirty, true, "体力数量变化置 itemsDirty")
  assertEqual(itemCountById(profile, ENERGY), 103, "体力按 itemId=21000004 落盘")
  assertEqual(profile.energyState.lastSettleStamp, START + 360 * 3 + 100, "lastSettleStamp 推进")
  local revision1 = storeC.revision()
  local same = energyC.sync_time()
  assertEqual(same.curEnergy, 103, "同刻重复 sync 不重复恢复")
  assertEqual(storeC.revision(), revision1, "同刻重复 sync 不写存档")
  now = now + 260
  local info2 = energyC.sync_time()
  assertEqual(info2.curEnergy, 104, "余数走满再恢复 1 点")
  assertEqual(info2.nextRecoverStamp, START + 360 * 5, "下一点推进一个间隔")
end

-- ============ 场景 4：长时间离线封顶到 max_energy ============
do
  local storeD, energyD = newHarness("energy-long")
  energyD.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1})
  now = now + 10 * 86400
  local info = energyD.sync_time()
  assertEqual(info.curEnergy, 184, "长离线恢复到上限封顶")
  assertEqual(info.nextRecoverStamp, 0, "封顶后无下次恢复")
  assertEqual(info.recoverDoneStamp, START + 360 * 84, "recoverDoneStamp 记录最后一点到达时刻")
  local profile = storeD.load()
  assertEqual(itemCountById(profile, ENERGY), 184, "落盘体力封顶 184")
  assertEqual(profile.energyState.nextRecoverStamp, 0, "落盘封顶状态")
  assertEqual(profile.energyRecoverDay, timeModule.day_key(now), "跨天同步日界一并推进")
  local revision1 = storeD.revision()
  now = now + 3600
  local again = energyD.sync_time()
  assertEqual(again.curEnergy, 184, "封顶后同天继续离线不超额")
  assertEqual(storeD.revision(), revision1, "封顶后同天不再写存档")
  now = now + 10 * 86400
  local again2 = energyD.sync_time()
  assertEqual(again2.curEnergy, 184, "跨天封顶体力仍不超额")
  assertEqual(storeD.revision(), revision1 + 1, "跨天仅日界推进落盘一次")
  local revision2 = storeD.revision()
  energyD.sync_time()
  assertEqual(storeD.revision(), revision2, "跨天后同天重复 sync 不写存档")
end

-- ============ 场景 4b：没有体力物品堆时从 0 恢复并新建堆 ============
do
  local storeD2, energyD2 = newHarness("energy-nostack", {items = itemsWithoutEnergy()})
  local info = energyD2.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1}).info
  assertEqual(info.curEnergy, 0, "无体力堆从 0 开始")
  now = now + 360
  local info2 = energyD2.handlers.GetEnergyRecoverInfoReq({}, {sequence = 2}).info
  assertEqual(info2.curEnergy, 1, "恢复 1 点")
  local profile = storeD2.load()
  assertEqual(itemCountById(profile, ENERGY), 1, "新建体力堆")
  local stack
  for _, item in ipairs(profile.items) do
    if item.itemId == ENERGY then stack = item end
  end
  assertEqual(stack.itemUid, 100001, "新堆分配 nextItemUid")
  assertEqual(stack.uin, 10001, "新堆 uin")
  assertEqual(stack.expireStamp, 0, "新堆不过期")
end

-- ============ 场景 5：购买——阶梯价格、扣钻、次数与可查询状态 ============
do
  local storeE, energyE = newHarness("energy-buy")
  local revision0 = storeE.revision()
  local rsp = energyE.handlers.BuyCountResourceReq({timesType = 1, count = 2}, {sequence = 1})
  assertEqual(rsp.timesType, 1, "回包 timesType")
  assertEqual(rsp.cntResources[1], 2, "cntResources[1] 已购次数")
  local allowed = {timesType = true, cntResources = true}
  for key in pairs(rsp) do
    assertTrue(allowed[key], "购买回执出现协议外字段：" .. tostring(key))
  end
  assertEqual(storeE.revision(), revision0 + 1, "购买落盘一次")
  local profile = storeE.load()
  assertEqual(profile.energyRecover, 2, "curBuyTimes 存 profile.energyRecover")
  assertEqual(itemCountByUid(profile, 6001), 0, "第一堆钻石 100 扣完")
  assertEqual(itemCountByUid(profile, 6007), 860, "第二堆钻石扣 40（阶梯 60+80=140）")
  assertEqual(itemCountByUid(profile, 6002), 300, "购买体力 +200")
  assertEqual(profile.itemsDirty, true, "购买置 itemsDirty")
  local info = energyE.handlers.GetEnergyRecoverInfoReq({}, {sequence = 2}).info
  assertEqual(info.curEnergy, 300, "购买后可查询体力")
  assertEqual(info.energyRecoverLimit, 184, "购买后可查询上限")
  assertEqual(info.curBuyTimes, 2, "购买后可查询次数")
  assertEqual(info.maxBuyTimes, 8, "购买后可查询次数上限")
  assertEqual(info.nextRecoverStamp, 0, "超出恢复上限后不再恢复")
  assertEqual(info.recoverDoneStamp, START, "购买溢出时恢复完成时刻为当前")
  local rsp2 = energyE.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 3})
  assertEqual(rsp2.cntResources[1], 3, "第三次购买")
  local profile2 = storeE.load()
  assertEqual(itemCountByUid(profile2, 6007), 760, "第三阶梯扣 100")
  assertEqual(itemCountByUid(profile2, 6002), 400, "第三次购买体力 +100")
  assertEqual(profile2.energyRecover, 3, "次数累计")
end

-- ============ 场景 6：购买拒绝——类型/数量/超次数/余额/溢出，整体回滚 ============
do
  local storeF, energyF = newHarness("energy-buy-reject")
  local errType = expectRejected(storeF, function()
    energyF.handlers.BuyCountResourceReq({timesType = 2, count = 1}, {sequence = 1})
  end, "timesType=2 拒绝")
  assertTrue(errType:find("timesType") ~= nil or errType:find("类型") ~= nil, "错误需指明类型：" .. errType)
  expectRejected(storeF, function()
    energyF.handlers.BuyCountResourceReq({count = 1}, {sequence = 2})
  end, "缺 timesType 拒绝")
  local badCounts = {0, -1, 1.5, "2", true}
  for index, count in ipairs(badCounts) do
    expectRejected(storeF, function()
      energyF.handlers.BuyCountResourceReq({timesType = 1, count = count}, {sequence = 10 + index})
    end, "非法购买数量 " .. tostring(count) .. " 拒绝")
  end
  expectRejected(storeF, function()
    energyF.handlers.BuyCountResourceReq(nil, {sequence = 20})
  end, "空购买消息拒绝")
  expectRejected(storeF, function()
    energyF.handlers.BuyCountResourceReq({timesType = 1, count = 1}, nil)
  end, "购买缺 head 拒绝")
  local errSeq = expectRejected(storeF, function()
    energyF.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {})
  end, "购买缺 sequence 拒绝")
  assertTrue(errSeq:find("sequence") ~= nil, "错误需指明 sequence：" .. errSeq)

  local storeF2, energyF2 = newHarness("energy-buy-max")
  do
    local p = storeF2.load()
    p.energyRecover = 7
    storeF2.save(p)
  end
  expectRejected(storeF2, function()
    energyF2.handlers.BuyCountResourceReq({timesType = 1, count = 2}, {sequence = 1})
  end, "7+2 超 8 次上限拒绝")
  local okRsp = energyF2.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 2})
  assertEqual(okRsp.cntResources[1], 8, "第 8 次可购买")
  assertEqual(itemCountByUid(storeF2.load(), 6007), 800, "第八阶梯扣 200")
  expectRejected(storeF2, function()
    energyF2.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 3})
  end, "8 次后拒绝再购")

  local poorItems = defaultItems()
  poorItems[1].count = 30
  poorItems[2].count = 20
  local storeF3, energyF3 = newHarness("energy-buy-poor", {items = poorItems})
  expectRejected(storeF3, function()
    energyF3.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  end, "钻石不足（50 < 60）拒绝")
  assertEqual(itemCountById(storeF3.load(), ENERGY), 100, "余额不足体力不变")
  assertEqual(storeF3.load().energyRecover, nil, "余额不足次数不变")

  local storeF4, energyF4 = newHarness("energy-buy-overflow", {items = itemsWithEnergy(1600)})
  expectRejected(storeF4, function()
    energyF4.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  end, "购买后 1700 超 BaseFixed[70010003]=1650 拒绝")
  assertEqual(itemCountById(storeF4.load(), ENERGY), 1600, "溢出拒绝体力不变")
  assertEqual(itemCountById(storeF4.load(), DIAMOND), 1000, "溢出拒绝钻石不变")
end

-- ============ 场景 7：兑换——按 uid 扣减、view_item 换算、溢出上限 ============
do
  local storeG, energyG = newHarness("energy-exchange")
  local revision0 = storeG.revision()
  local rsp = energyG.handlers.ExchangeEnergyReq({items = {[6003] = 2, [6004] = 1}}, {sequence = 1})
  assertEqual(type(rsp), "table", "兑换回执为表")
  assertEqual(next(rsp), nil, "ExchangeEnergyRsp 协议为空消息")
  assertEqual(storeG.revision(), revision0 + 1, "兑换落盘一次")
  local profile = storeG.load()
  assertEqual(itemCountByUid(profile, 6003), 3, "按 uid 扣 2 个 30 体力药")
  assertEqual(itemCountByUid(profile, 6004), 1, "按 uid 扣 1 个 120 体力药")
  assertEqual(itemCountByUid(profile, 6002), 280, "体力 +2*30+120=180")
  assertEqual(profile.itemsDirty, true, "兑换置 itemsDirty")
  assertEqual(profile.energyRecover, nil, "兑换不动购买次数")
  local rspBig = energyG.handlers.ExchangeEnergyReq({items = {["9007199254740993"] = 1}}, {sequence = 2})
  assertEqual(type(rspBig), "table", "字符串 64 位 uid 键可兑换")
  local profile2 = storeG.load()
  assertEqual(itemCountByUid(profile2, UID_BIG), 0, "字符串键命中 64 位 uid 堆")
  assertEqual(itemCountByUid(profile2, 6002), 580, "300 体力药入账")
  local rspBig2 = energyG.handlers.ExchangeEnergyReq({items = {[UID_BIG2] = 1}}, {sequence = 3})
  assertEqual(type(rspBig2), "table", "数字 64 位 uid 键可兑换")
  assertEqual(itemCountByUid(storeG.load(), UID_BIG2), 0, "数字键命中第二堆 64 位 uid")
  assertEqual(itemCountByUid(storeG.load(), 6002), 700, "120 体力药入账")
  local info = energyG.handlers.GetEnergyRecoverInfoReq({}, {sequence = 4}).info
  assertEqual(info.curEnergy, 700, "兑换后可查询体力")
  assertEqual(info.curBuyTimes, 0, "兑换后购买次数仍为 0")
end

-- ============ 场景 7b：兑换与恢复共用统一事务（先结算恢复到当前） ============
do
  local storeG2, energyG2 = newHarness("energy-exchange-settle")
  energyG2.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1})
  now = now + 400
  energyG2.handlers.ExchangeEnergyReq({items = {[6003] = 1}}, {sequence = 2})
  local profile = storeG2.load()
  assertEqual(itemCountByUid(profile, 6002), 131, "先补 1 点恢复（100+1）再 +30")
  assertEqual(profile.energyState.nextRecoverStamp, START + 720, "恢复余数保留")
end

-- ============ 场景 7c：兑换拒绝——数量/归属/对象/溢出，整体回滚 ============
do
  local storeH, energyH = newHarness("energy-exchange-reject")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6004] = 5}}, {sequence = 1})
  end, "超过拥有数量拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6003] = 0}}, {sequence = 2})
  end, "0 数量拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6003] = -2}}, {sequence = 3})
  end, "负数量拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6003] = 1.5}}, {sequence = 4})
  end, "非整数数量拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6003] = "1"}}, {sequence = 5})
  end, "字符串数量拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[999999] = 1}}, {sequence = 6})
  end, "未知道具 uid 拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6005] = 1}}, {sequence = 7})
  end, "无 view_item 金币拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6006] = 1}}, {sequence = 8})
  end, "view_item 不含体力拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {}}, {sequence = 9})
  end, "空兑换表拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({}, {sequence = 10})
  end, "缺 items 拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = "x"}, {sequence = 11})
  end, "items 非表拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq(nil, {sequence = 12})
  end, "空兑换消息拒绝")
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6003] = 1}}, nil)
  end, "兑换缺 head 拒绝")
  local errSeq = expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6003] = 1}}, {})
  end, "兑换缺 sequence 拒绝")
  assertTrue(errSeq:find("sequence") ~= nil, "兑换错误需指明 sequence：" .. errSeq)
  expectRejected(storeH, function()
    energyH.handlers.ExchangeEnergyReq({items = {[6003] = 1, [999999] = 1}}, {sequence = 13})
  end, "混合合法与非法整体回滚")
  assertEqual(itemCountByUid(storeH.load(), 6003), 5, "整体回滚后药水不变")
  assertEqual(itemCountByUid(storeH.load(), 6002), 100, "整体回滚后体力不变")

  local dupItems = defaultItems()
  dupItems[6].count = 1
  local storeH2, energyH2 = newHarness("energy-exchange-dup", {items = dupItems})
  expectRejected(storeH2, function()
    energyH2.handlers.ExchangeEnergyReq({items = {[UID_BIG] = 1, ["9007199254740993"] = 1}}, {sequence = 1})
  end, "字符串与数字键指向同一堆合并计数，超拥有拒绝")

  local storeH3, energyH3 = newHarness("energy-exchange-overflow", {items = itemsWithEnergy(1600)})
  local okRsp = energyH3.handlers.ExchangeEnergyReq({items = {[6003] = 1}}, {sequence = 1})
  assertEqual(type(okRsp), "table", "1600+30=1630 未超 1650 可兑换")
  assertEqual(itemCountByUid(storeH3.load(), 6002), 1630, "兑换到 1630")
  expectRejected(storeH3, function()
    energyH3.handlers.ExchangeEnergyReq({items = {[6003] = 1}}, {sequence = 2})
  end, "1630+30=1660 超 BaseFixed[70010003] 拒绝")
  assertEqual(itemCountByUid(storeH3.load(), 6002), 1630, "溢出拒绝体力不变")
  assertEqual(itemCountByUid(storeH3.load(), 6003), 4, "溢出拒绝药水不变")
end

-- ============ 场景 8：同会话幂等——重发返回首次完整回执 ============
do
  local storeI, energyI = newHarness("energy-idem")
  local firstBuy = energyI.handlers.BuyCountResourceReq({timesType = 1, count = 2}, {sequence = 9})
  local revisionAfterBuy = storeI.revision()
  local replayBuy = energyI.handlers.BuyCountResourceReq({timesType = 1, count = 5}, {sequence = 9})
  assertEqual(serialize(replayBuy), serialize(firstBuy), "同 sequence 重发返回首次完整回执（即使参数不同）")
  assertEqual(storeI.revision(), revisionAfterBuy, "重发不推进版本")
  assertEqual(itemCountByUid(storeI.load(), 6002), 300, "重发不重复加体力")
  assertEqual(itemCountByUid(storeI.load(), 6007), 860, "重发不重复扣钻")
  assertEqual(storeI.load().energyRecover, 2, "重发不重复计次")
  local firstExchange = energyI.handlers.ExchangeEnergyReq({items = {[6003] = 1}}, {sequence = 9})
  assertEqual(itemCountByUid(storeI.load(), 6002), 330, "跨请求同 sequence 不串键（兑换正常结算）")
  local revisionAfterExchange = storeI.revision()
  local replayExchange = energyI.handlers.ExchangeEnergyReq({items = {[6003] = 4}}, {sequence = 9})
  assertEqual(serialize(replayExchange), serialize(firstExchange), "兑换重发返回首次回执")
  assertEqual(storeI.revision(), revisionAfterExchange, "兑换重发不推进版本")
  assertEqual(itemCountByUid(storeI.load(), 6003), 4, "兑换重发只扣一次")
  local replayBuyAgain = energyI.handlers.BuyCountResourceReq({timesType = 1, count = 2}, {sequence = 9})
  assertEqual(serialize(replayBuyAgain), serialize(firstBuy), "后续变更后重发仍返回首次购买回执")
end

-- ============ 场景 9：会话规则——新会话同 seq 合法、显式优先、nil=1 ============
do
  local storeJ, energyJ = newHarness("energy-session")
  do
    local p = storeJ.load()
    p.transactionSession = 1
    storeJ.save(p)
  end
  local energyJ1 = energyModule.new(storeJ, 1, clock)
  local firstJ = energyJ1.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(firstJ.cntResources[1], 1, "会话 1 首次购买")
  local replayJ1 = energyJ1.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(serialize(replayJ1), serialize(firstJ), "同会话同 sequence 返回首次回执")
  assertEqual(itemCountByUid(storeJ.load(), 6002), 200, "同会话重发不重复加体力")
  do
    local p = storeJ.load()
    p.transactionSession = 2
    storeJ.save(p)
  end
  local energyJ2 = energyModule.new(storeJ, 2, clock)
  local secondJ = energyJ2.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(secondJ.cntResources[1], 2, "新会话同 sequence 合法新操作不被旧回执吞掉")
  assertEqual(itemCountByUid(storeJ.load(), 6002), 300, "新会话再次加体力")
  assertEqual(itemCountByUid(storeJ.load(), 6001), 0, "新会话第二阶梯先扣完第一堆（40）")
  assertEqual(itemCountByUid(storeJ.load(), 6007), 860, "新会话第二阶梯扣钻 80（40+40）")
  local revisionJ = storeJ.revision()
  local replayJ2 = energyJ2.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(serialize(replayJ2), serialize(secondJ), "同新会话重发返回该会话首次回执")
  assertEqual(storeJ.revision(), revisionJ, "同新会话重发不推进版本")
  local replayJ1Again = energyJ1.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(serialize(replayJ1Again), serialize(firstJ), "旧会话回执按旧键取回不受影响")
  assertEqual(itemCountByUid(storeJ.load(), 6002), 300, "旧会话重发不改变现状")
  local fallback2 = energyModule.new(storeJ, nil, clock)
  local fallbackReplay = fallback2.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(serialize(fallbackReplay), serialize(secondJ), "未传 session 读取 transactionSession=2 与显式同键")
  do
    local p = storeJ.load()
    p.transactionSession = nil
    storeJ.save(p)
  end
  local fallback1 = energyModule.new(storeJ, nil, clock)
  local r1 = fallback1.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(serialize(r1), serialize(firstJ), "transactionSession 缺失回落会话 1 同键")
  local explicit1 = energyModule.new(storeJ, 1, clock)
  local r1Replay = explicit1.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(serialize(r1Replay), serialize(firstJ), "回落会话 1 与显式会话 1 同键")
  local _ = energyJ
end

-- ============ 场景 9b：session 必须为正整数（与 Growth 相同） ============
do
  local storeK = newHarness("energy-session-bad")
  local badSessions = {0, -2, 1.5, "2", true}
  for index, bad in ipairs(badSessions) do
    local err = expectRejected(storeK, function()
      return energyModule.new(storeK, bad, clock)
    end, "非法 session " .. tostring(bad) .. " 拒绝")
    if index == 1 then
      assertTrue(err:find("session") ~= nil, "错误需指明 session：" .. err)
    end
  end
  do
    local p = storeK.load()
    p.transactionSession = 0
    storeK.save(p)
  end
  expectRejected(storeK, function()
    return energyModule.new(storeK, nil, clock)
  end, "存档 transactionSession 非正整数拒绝而不是猜")
  do
    local p = storeK.load()
    p.transactionSession = 3
    storeK.save(p)
  end
  local energyK = energyModule.new(storeK, nil, clock)
  local rspK = energyK.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(rspK.cntResources[1], 1, "合法 transactionSession 正常结算")
  local okClock = pcall(function() return energyModule.new(storeK, 1, "not-a-function") end)
  assertEqual(okClock, false, "非函数 clock 拒绝")
end

-- ============ 场景 10：重启恢复——状态、回执、新会话 ============
do
  local storeL1, energyL1 = newHarness("energy-restart")
  do
    local p = storeL1.load()
    p.transactionSession = 1
    storeL1.save(p)
  end
  local energyR1 = energyModule.new(storeL1, 1, clock)
  local firstBuy = energyR1.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  energyR1.handlers.ExchangeEnergyReq({items = {[6003] = 2}}, {sequence = 2})
  now = now + 360 * 2 + 10
  energyR1.sync_time()
  local storeL2 = profileModule.new_store("energy-restart")
  local profile = storeL2.load()
  assertEqual(itemCountById(profile, ENERGY), 260, "重启后体力恢复（100+100+60，溢出后恢复停止）")
  assertEqual(profile.energyRecover, 1, "重启后购买次数恢复")
  assertEqual(profile.itemsDirty, true, "重启后 itemsDirty 保留")
  assertEqual(profile.energyState.nextRecoverStamp, 0, "重启后恢复状态保留（溢出已封顶）")
  local energyR2 = energyModule.new(storeL2, 1, clock)
  local revisionBefore = storeL2.revision()
  local replay = energyR2.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(serialize(replay), serialize(firstBuy), "重启后同会话同 sequence 返回首次回执")
  assertEqual(storeL2.revision(), revisionBefore, "重启后重发不推进版本")
  assertEqual(itemCountById(storeL2.load(), ENERGY), 260, "重启后重发不重复加体力")
  local replayExchange = energyR2.handlers.ExchangeEnergyReq({items = {[6003] = 5}}, {sequence = 2})
  assertEqual(serialize(replayExchange), serialize({}), "重启后兑换重发返回首次空回执")
  assertEqual(itemCountByUid(storeL2.load(), 6003), 3, "重启后兑换重发不重复扣")
  local energyR3 = energyModule.new(storeL2, 2, clock)
  local second = energyR3.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(second.cntResources[1], 2, "重启后新会话同 sequence 合法新操作")
  assertEqual(itemCountById(storeL2.load(), ENERGY), 360, "新会话购买生效（260+100）")
end

-- ============ 场景 11：缺配置明确报错而不是猜 ============
do
  local storeM, energyM = newHarness("energy-nolevel", {level = 99})
  expectRejected(storeM, function()
    energyM.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1})
  end, "缺 BasePlayerLevelUp[99] 拒绝而不是猜上限")

  local storeN, energyN = newHarness("energy-nofixed")
  local originalGetConfig = TableData.GetConfig
  TableData.GetConfig = function(id, tableName)
    if tableName == "BaseFixed" and id == 70010002 then return nil end
    return originalGetConfig(id, tableName)
  end
  local ok = pcall(function()
    energyN.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1})
  end)
  TableData.GetConfig = originalGetConfig
  assertEqual(ok, false, "缺 BaseFixed 70010002 拒绝而不是写死 360")
  local retry = energyN.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1})
  assertEqual(retry.info.nextRecoverStamp, START + 360, "恢复配置后正常")

  local storeO, energyO = newHarness("energy-nobuytime")
  local originalGetTable = TableData.GetTable
  TableData.GetTable = function(tableName)
    if tableName == "BaseBuyTime" then return nil end
    return originalGetTable(tableName)
  end
  local okBuy = pcall(function()
    energyO.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  end)
  TableData.GetTable = originalGetTable
  assertEqual(okBuy, false, "缺 BaseBuyTime 拒绝而不是猜价格")
  assertEqual(itemCountById(storeO.load(), DIAMOND), 1000, "缺配置钻石不变")

  local storeP, energyP = newHarness("energy-noitem")
  local originalGetConfig2 = TableData.GetConfig
  TableData.GetConfig = function(id, tableName)
    if tableName == "BaseItem" then return nil end
    return originalGetConfig2(id, tableName)
  end
  local okExchange = pcall(function()
    energyP.handlers.ExchangeEnergyReq({items = {[6003] = 1}}, {sequence = 1})
  end)
  TableData.GetConfig = originalGetConfig2
  assertEqual(okExchange, false, "缺 BaseItem 拒绝而不是猜兑换比")
  assertEqual(itemCountByUid(storeP.load(), 6003), 5, "缺配置药水不变")
end

-- ============ 场景 12：购买次数 05:00（UTC+8）日重置 ============
-- 12a：首次同步只记录日界，不清空既有购买次数（老存档无 energyRecoverDay）
do
  local storeQ, energyQ = newHarness("energy-day-init")
  do
    local p = storeQ.load()
    p.energyRecover = 3
    storeQ.save(p)
  end
  local revision0 = storeQ.revision()
  local info = energyQ.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1}).info
  assertEqual(info.curBuyTimes, 3, "首次同步不清空既有购买次数")
  assertEqual(storeQ.revision(), revision0 + 1, "首次同步落盘一次")
  local profile = storeQ.load()
  assertEqual(profile.energyRecoverDay, "2024-01-01", "首次同步记录当天日界")
  assertEqual(profile.energyRecover, 3, "既有购买次数保留")
end

-- 12b：04:59:59 不重置、05:00 整重置，重置后从第一阶梯重新购买
do
  local storeR, energyR = newHarness("energy-day-edge")
  energyR.handlers.BuyCountResourceReq({timesType = 1, count = 2}, {sequence = 1})
  local info1 = energyR.handlers.GetEnergyRecoverInfoReq({}, {sequence = 2}).info
  assertEqual(info1.curBuyTimes, 2, "当天已购 2 次")
  assertEqual(storeR.load().energyRecoverDay, "2024-01-01", "购买当天已记录日界")
  local revision1 = storeR.revision()
  now = START + 86399
  local info2 = energyR.handlers.GetEnergyRecoverInfoReq({}, {sequence = 3}).info
  assertEqual(info2.curBuyTimes, 2, "次日 04:59:59 仍属当天不重置")
  assertEqual(storeR.load().energyRecoverDay, "2024-01-01", "04:59:59 日界不变")
  assertEqual(storeR.revision(), revision1, "同游戏日重复同步不写存档")
  now = START + 86400
  local info3 = energyR.handlers.GetEnergyRecoverInfoReq({}, {sequence = 4}).info
  assertEqual(info3.curBuyTimes, 0, "05:00 整购买次数重置为 0")
  assertEqual(storeR.revision(), revision1 + 1, "跨 05:00 重置落盘一次")
  local profile = storeR.load()
  assertEqual(profile.energyRecoverDay, "2024-01-02", "05:00 日界推进")
  assertEqual(profile.energyRecover, 0, "落盘购买次数归零")
  assertEqual(itemCountById(profile, ENERGY), 300, "日重置不动体力数量")
  local revision2 = storeR.revision()
  energyR.handlers.GetEnergyRecoverInfoReq({}, {sequence = 5})
  assertEqual(storeR.revision(), revision2, "重置后同天重复同步不再写")
  local rsp = energyR.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 6})
  assertEqual(rsp.cntResources[1], 1, "重置后购买从 0 重新计次")
  local profile2 = storeR.load()
  assertEqual(itemCountByUid(profile2, 6007), 800, "重置后首购按第一阶梯扣 60")
  assertEqual(profile2.energyRecover, 1, "重置后次数重新累计")
end

-- 12c：重启后新 session 同天不再次重置
do
  local storeS1 = newHarness("energy-day-restart")
  do
    local p = storeS1.load()
    p.transactionSession = 1
    storeS1.save(p)
  end
  local energyD1 = energyModule.new(storeS1, 1, clock)
  energyD1.handlers.BuyCountResourceReq({timesType = 1, count = 3}, {sequence = 1})
  now = START + 86400
  local info1 = energyD1.handlers.GetEnergyRecoverInfoReq({}, {sequence = 2}).info
  assertEqual(info1.curBuyTimes, 0, "跨 05:00 重置购买次数")
  assertEqual(storeS1.load().energyRecoverDay, "2024-01-02", "日界推进落盘")
  local storeS2 = profileModule.new_store("energy-day-restart")
  local energyD2 = energyModule.new(storeS2, 2, clock)
  local revision0 = storeS2.revision()
  local info2 = energyD2.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1}).info
  assertEqual(info2.curBuyTimes, 0, "重启后新 session 同天保持重置后次数")
  assertEqual(storeS2.revision(), revision0, "重启后同天不再写日界")
  assertEqual(storeS2.load().energyRecoverDay, "2024-01-02", "重启后日界不反复")
  local rsp = energyD2.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 1})
  assertEqual(rsp.cntResources[1], 1, "重启新 session 同天购买从重置后 0 起计")
  assertEqual(itemCountByUid(storeS2.load(), 6007), 700, "重启后首购按第一阶梯扣 60")
end

-- 12d：跨 05:00 与多个恢复间隔——重置与恢复同事务结算，计时余数保留
do
  local storeT, energyT = newHarness("energy-day-tick", {items = itemsWithEnergy(50)})
  now = START + 86400 - 1000
  energyT.handlers.GetEnergyRecoverInfoReq({}, {sequence = 1})
  local profile0 = storeT.load()
  assertEqual(profile0.energyRecoverDay, "2024-01-01", "04:43 首次同步记录当天日界")
  assertEqual(profile0.energyState.nextRecoverStamp, START + 86400 - 640, "初始恢复计时")
  energyT.handlers.BuyCountResourceReq({timesType = 1, count = 1}, {sequence = 2})
  assertEqual(storeT.load().energyRecover, 1, "当天购买 1 次")
  now = START + 86400 + 260
  local revision0 = storeT.revision()
  local info = energyT.sync_time()
  assertEqual(info.curBuyTimes, 0, "跨 05:00 购买次数重置")
  assertEqual(info.curEnergy, 153, "跨 3 个恢复间隔恢复 3 点（50+100+3）")
  assertEqual(info.nextRecoverStamp, START + 86400 - 640 + 360 * 3, "重置不清恢复计时，余数保留")
  assertEqual(storeT.revision(), revision0 + 1, "重置与恢复合并落盘一次")
  local profile = storeT.load()
  assertEqual(profile.energyRecoverDay, "2024-01-02", "日界推进")
  assertEqual(profile.energyRecover, 0, "购买次数归零")
  assertEqual(profile.energyState.nextRecoverStamp, START + 86400 - 640 + 360 * 3, "落盘恢复计时连续")
  assertEqual(itemCountById(profile, ENERGY), 153, "体力按间隔落盘")
  local revision1 = storeT.revision()
  energyT.sync_time()
  assertEqual(storeT.revision(), revision1, "重置后同刻重复 sync 不写存档")
end

print("OFFLINE_ENERGY_LUA_OK")
