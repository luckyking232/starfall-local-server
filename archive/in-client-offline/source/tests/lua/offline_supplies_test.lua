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

local DIAMOND = 21000001
local RECHARGE = 21000002
local COIN = 21000003
local ENERGY = 21000004
local ROLE_EXP = 21000005
local GUILD_EXP = 21000016
local CARD_EXP_ITEM = 21010001
local GUILD_TOKEN = 21000201
local GUILD_TOKEN2 = 21000202
local SIGN_BADGE = 21100001
local UID_BIG = 9007199254740993
local UID_BIG2 = 9007199254740995

-- 最小合成 TableData：数值与真实 BaseFixed/BaseActivity/BaseActivityCheckIn/
-- BaseActivitySignIn/BaseActivityVitGet/BaseItem/BasePlayerLevelUp 一致；
-- 70990xxx/7007399x 为覆盖边界而合成的行，字段形状与真实行一致
local baseFixed = {
  [70010003] = {id = 70010003, int_value = 1650},
}

local basePlayerLevelUp = {
  [1] = {id = 1, next_exp = 15, max_energy = 80},
  [2] = {id = 2, next_exp = 10, max_energy = 85},
  [3] = {id = 3, next_exp = 15, max_energy = 90},
  [20] = {id = 20, next_exp = 230, max_energy = 180},
  [21] = {id = 21, next_exp = 245, max_energy = 184},
}

local baseActivity = {
  -- 真实新手签到活动（type_sub=10，parameter="10" 对应 BaseActivityCheckIn type=10）
  [70060410] = {id = 70060410, type = 10118, type_sub = 10, parameter = "10", sort = 99},
  -- 真实搜查活动（type=10123 非签到，parameter 非数字）
  [70060412] = {id = 70060412, type = 10123, parameter = "1|0:0|14", sort = 3},
  -- 合成：签到类型但 BaseActivityCheckIn 无 type=93 行
  [70990004] = {id = 70990004, type = 10118, type_sub = 1, parameter = "93"},
  -- 合成：角色经验奖励（真实规则入账）
  [70990001] = {id = 70990001, type = 10118, type_sub = 1, parameter = "90"},
  -- 合成：不支持的 tupleType=2 奖励（明确拒绝）
  [70990002] = {id = 70990002, type = 10118, type_sub = 1, parameter = "91"},
  -- 合成：含公会经验的奖励（离线无公会不入账不展示）
  [70990003] = {id = 70990003, type = 10118, type_sub = 1, parameter = "92"},
}

local baseActivityCheckIn = {
  [70801001] = {id = 70801001, type = 10, day = 1, reward = {"1:21000001:500", "1:21000003:20000"}},
  [70801002] = {id = 70801002, type = 10, day = 2, reward = {"1:21000002:4", "1:21010001:10000"}},
  [70801003] = {id = 70801003, type = 10, day = 3, reward = {"1:21000001:500", "1:21000003:20000"}},
  [70801004] = {id = 70801004, type = 10, day = 4, reward = {"1:21000002:4", "1:21010001:10000"}},
  [70801005] = {id = 70801005, type = 10, day = 5, reward = {"1:21000001:1000", "1:21000003:40000"}},
  [70801006] = {id = 70801006, type = 10, day = 6, reward = {"1:21000002:4", "1:21010001:20000"}},
  [70801007] = {id = 70801007, type = 10, day = 7, reward = {"1:21000001:1000", "1:21000003:40000"}},
  [70801008] = {id = 70801008, type = 10, day = 8, reward = {"1:21000002:4", "1:21010001:20000"}},
  [70801009] = {id = 70801009, type = 10, day = 9, reward = {"1:21100001:10", "1:21000003:80000"}},
  [70900001] = {id = 70900001, type = 90, day = 1, reward = {"1:21000005:300"}},
  [70910001] = {id = 70910001, type = 91, day = 1, reward = {"2:24000101:1"}},
  [70920001] = {id = 70920001, type = 92, day = 1, reward = {"1:21000016:20", "1:21000003:100"}},
}

local baseActivitySignIn = {
  [70060101] = {id = 70060101, index = 1, reward = {
    "1:21000003:2000",
    "1:21010001:2500",
    "1:21000003:3000",
    "1:21000201:40",
    "1:21000003:4000",
    "1:21010001:2500",
    "1:21000202:2",
  }},
}

local baseActivityVitGet = {
  [70073101] = {id = 70073101, icon = "InitialEnergy:Energy_1001",
    time = {"0700:2400", "0000:0500"}, reward = {"1:21000004:60"}, extra_cost = {"1:21000001:20"}},
  [70073102] = {id = 70073102, icon = "InitialEnergy:Energy_1003",
    time = {"1200:2400", "0000:0500"}, reward = {"1:21000004:60"}, extra_cost = {"1:21000001:20"}},
  [70073103] = {id = 70073103, icon = "InitialEnergy:Energy_1000",
    time = {"1800:2400", "0000:0500"}, reward = {"1:21000004:60"}, extra_cost = {"1:21000001:20"}},
  [70073104] = {id = 70073104, icon = "InitialEnergy:Energy_1002",
    time = {"2100:2400", "0000:0500"}, reward = {"1:21000004:60"}, extra_cost = {"1:21000001:20"}},
}

-- 合成坏行不进入共享配置表，仅在对应用例内临时注入（形状与真实行一致）
local syntheticVitGet = {
  -- 时段无法解析（明确拒绝而不是猜）
  [70073998] = {id = 70073998, time = {"xx"}, reward = {"1:21000004:60"}, extra_cost = {"1:21000001:20"}},
  -- 补领消耗不是普通物品（明确拒绝）
  [70073999] = {id = 70073999, time = {"0000:0500"}, reward = {"1:21000004:60"}, extra_cost = {"2:24000101:1"}},
}

local function withSyntheticVitGet(fn)
  local originalGetConfig = TableData.GetConfig
  TableData.GetConfig = function(id, tableName)
    if tableName == "BaseActivityVitGet" and syntheticVitGet[id] then
      return syntheticVitGet[id]
    end
    return originalGetConfig(id, tableName)
  end
  local ok, err = pcall(fn)
  TableData.GetConfig = originalGetConfig
  if not ok then
    error(err)
  end
end

local baseItem = {
  [DIAMOND] = {id = DIAMOND, type = 1},
  [RECHARGE] = {id = RECHARGE, type = 2},
  [COIN] = {id = COIN, type = 3},
  [ENERGY] = {id = ENERGY, type = 4},
  [ROLE_EXP] = {id = ROLE_EXP, type = 5},
  [GUILD_EXP] = {id = GUILD_EXP, type = 10},
  [CARD_EXP_ITEM] = {id = CARD_EXP_ITEM, type = 101},
  [GUILD_TOKEN] = {id = GUILD_TOKEN, type = 102},
  [GUILD_TOKEN2] = {id = GUILD_TOKEN2, type = 102},
  [SIGN_BADGE] = {id = SIGN_BADGE, type = 102},
}

local configTables = {
  BaseFixed = baseFixed,
  BasePlayerLevelUp = basePlayerLevelUp,
  BaseActivity = baseActivity,
  BaseActivityCheckIn = baseActivityCheckIn,
  BaseActivitySignIn = baseActivitySignIn,
  BaseActivityVitGet = baseActivityVitGet,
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
local suppliesModule = require("OfflineSupplies")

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

-- 2024-01-01 05:00:00 UTC+8（= 2023-12-31T21:00:00Z），UTC+8 当日 00:00 = 1704038400
local START = 1704056400
local MIDNIGHT = 1704038400
local now = START
local function clock() return now end
local function resetClock() now = START end
local function at(hour, minute)
  now = MIDNIGHT + hour * 3600 + (minute or 0) * 60
end

local function defaultItems()
  return {
    {itemUid = 6001, uin = 10001, itemId = DIAMOND, count = 100, expireStamp = 0},
    {itemUid = 6002, uin = 10001, itemId = COIN, count = 50, expireStamp = 0},
    {itemUid = 6003, uin = 10001, itemId = ENERGY, count = 100, expireStamp = 0},
    {itemUid = UID_BIG, uin = 10001, itemId = RECHARGE, count = 1, expireStamp = 0},
  }
end

-- 与 build/device-offline-seed-extended/GetActivityAllRsp.pb 解码形状一致：
-- signInAct[1] = {baseInfo={activityId=70060410}, curDay=…}（startStamp/endStamp/isTodaySignIn 缺省）
local function defaultActivityAll(curDay)
  return {
    signInAct = {
      {baseInfo = {activityId = 70060410}, curDay = curDay or 0, isTodaySignIn = false},
    },
    stageAct = {},
    searchAct = {},
    turnAct = {},
    dropAct = {},
  }
end

local function newHarness(slot, options)
  options = options or {}
  resetClock()
  local store = profileModule.new_store(slot)
  local profile = {
    actor = {uin = 10001, name = "单机玩家", level = options.level or 21, exp = options.exp or 0},
    items = options.items or defaultItems(),
    cardList = {},
    badges = {},
    teams = {},
    sceneInfos = {},
  }
  if options.nextItemUid then
    profile.nextItemUid = options.nextItemUid
  end
  if not options.noActivity then
    profile.activityAll = options.activityAll or defaultActivityAll()
  end
  if not options.noActorSignIn then
    -- 与真实 GetActorSignInRsp.pb 解码一致：仅 signStat=10000，缺省字段不伪造
    profile.actorSignIn = options.actorSignIn or {signStat = 10000}
  end
  if not options.noSupply then
    -- 与真实 GetSupplyInfoRsp.pb 解码一致：空消息
    profile.supply = options.supply or {}
  end
  store.save(profile)
  return store, suppliesModule.new(store, options.session, clock)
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

local function findStack(profile, itemId)
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then return item end
  end
  return nil
end

local function findSignEntry(profile, activityId)
  for _, entry in ipairs((profile.activityAll or {}).signInAct or {}) do
    if type(entry) == "table" and type(entry.baseInfo) == "table"
        and entry.baseInfo.activityId == activityId then
      return entry
    end
  end
  return nil
end

-- ============ 模块形状 ============
assertEqual(type(suppliesModule.new), "function", "OfflineSupplies.new 存在")
do
  local _, probe = newHarness("supplies-probe")
  local names = {}
  for name in pairs(probe.handlers) do table.insert(names, name) end
  table.sort(names)
  assertEqual(serialize(names),
    serialize({"ActivitySignInReq", "ActorSignInReq", "RewardSupplyReq"}),
    "handlers 恰好三个签到/补给请求")
  assertEqual(type(probe.sync_time), "function", "sync_time 存在")
end
do
  local ok = pcall(function() return suppliesModule.new(nil) end)
  assertEqual(ok, false, "缺 store 拒绝")
  local storeX = profileModule.new_store("supplies-noprofile")
  local suppliesX = suppliesModule.new(storeX, nil, clock)
  local okReq, errReq = pcall(function()
    return suppliesX.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  end)
  assertEqual(okReq, false, "无归档签到明确报错而不是伪造")
  assertTrue(tostring(errReq):find("存档") ~= nil, "错误需指明存档：" .. tostring(errReq))
  local okSign, errSign = pcall(function()
    return suppliesX.handlers.ActorSignInReq({}, {sequence = 2})
  end)
  assertEqual(okSign, false, "无归档公会签到明确报错而不是伪造")
  assertTrue(tostring(errSign):find("存档") ~= nil, "错误需指明存档：" .. tostring(errSign))
  local okSupply, errSupply = pcall(function()
    return suppliesX.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 3})
  end)
  assertEqual(okSupply, false, "无归档补给明确报错而不是伪造")
  assertTrue(tostring(errSupply):find("存档") ~= nil, "错误需指明存档：" .. tostring(errSupply))
end

-- ============ 场景 1：新手活动签到——首日可签、回执符合协议 ============
do
  local storeA, suppliesA = newHarness("supplies-sign-day1")
  local revision0 = storeA.revision()
  local rsp = suppliesA.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  assertEqual(storeA.revision(), revision0 + 1, "签到落盘一次")
  local allowed = {rewards = true, signInAct = true}
  for key in pairs(rsp) do
    assertTrue(allowed[key], "签到回执出现协议外字段：" .. tostring(key))
  end
  assertEqual(#rsp.rewards, 2, "首日两项奖励")
  local first = rsp.rewards[1]
  assertEqual(first.tupleType, 1, "奖励 tupleType=ITEM")
  assertEqual(first.itemId, DIAMOND, "首日奖励 1 为绑定钻石")
  assertEqual(first.count, 500, "首日绑定钻石 500")
  assertEqual(first.itemUid, nil, "ItemTuple 字段名是 uid 不是 itemUid")
  assertEqual(first.uid, 6001, "并入既有钻石堆 uid")
  local second = rsp.rewards[2]
  assertEqual(second.itemId, COIN, "首日奖励 2 为金币")
  assertEqual(second.count, 20000, "首日金币 20000")
  assertEqual(second.uid, 6002, "并入既有金币堆 uid")
  for _, tuple in ipairs(rsp.rewards) do
    local tupleAllowed = {tupleType = true, itemId = true, count = true, uid = true}
    for key in pairs(tuple) do
      assertTrue(tupleAllowed[key], "ItemTuple 出现协议外字段：" .. tostring(key))
    end
  end
  assertEqual(rsp.signInAct.baseInfo.activityId, 70060410, "回执 signInAct.baseInfo.activityId")
  assertEqual(rsp.signInAct.curDay, 1, "回执 curDay=1")
  assertEqual(rsp.signInAct.isTodaySignIn, true, "回执 isTodaySignIn=true")
  assertEqual(rsp.signInAct.baseInfo.endStamp or 0, 0, "常驻活动 endStamp=0")
  local profile = storeA.load()
  assertEqual(itemCountById(profile, DIAMOND), 600, "绑定钻石入账 100+500")
  assertEqual(itemCountById(profile, COIN), 20050, "金币入账 50+20000")
  assertEqual(profile.itemsDirty, true, "签到置 itemsDirty")
  assertEqual(profile.activityDirty, true, "签到置 activityDirty")
  local entry = findSignEntry(profile, 70060410)
  assertEqual(entry.curDay, 1, "存档 signInAct curDay=1")
  assertEqual(entry.isTodaySignIn, true, "存档 signInAct isTodaySignIn=true")
end

-- ============ 场景 2：当日已签拒绝——同会话新 sequence 与新 session 都不得重发 ============
do
  local storeB, suppliesB = newHarness("supplies-sign-dup")
  suppliesB.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  local err = expectRejected(storeB, function()
    suppliesB.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 2})
  end, "当日已签同会话拒绝")
  assertTrue(err:find("已签") ~= nil or err:find("今日") ~= nil, "错误需指明已签到：" .. err)
  local suppliesB2 = suppliesModule.new(storeB, 2, clock)
  local err2 = expectRejected(storeB, function()
    suppliesB2.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  end, "新 session 同日同奖励不得重复发")
  assertTrue(err2:find("已签") ~= nil or err2:find("今日") ~= nil, "错误需指明已签到：" .. err2)
  assertEqual(itemCountById(storeB.load(), DIAMOND), 600, "拒绝后钻石不重复入账")
  assertEqual(storeB.load().actorSignIn.signStat, 10000, "活动签到不影响公会签到状态")
end

-- ============ 场景 3：同会话重发返回首次完整回执 ============
do
  local storeC, suppliesC = newHarness("supplies-sign-idem")
  local first = suppliesC.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 9})
  local revisionAfter = storeC.revision()
  local replay = suppliesC.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 9})
  assertEqual(serialize(replay), serialize(first), "同 sequence 重发返回首次完整回执")
  assertEqual(storeC.revision(), revisionAfter, "重发不推进版本")
  assertEqual(itemCountById(storeC.load(), DIAMOND), 600, "重发不重复入账")
  assertEqual(findSignEntry(storeC.load(), 70060410).curDay, 1, "重发不推进 curDay")
  now = now + 86400
  local secondDay = suppliesC.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 9})
  assertEqual(secondDay.signInAct.curDay, 2, "次日同 sequence 属新业务（日界入键）可再签")
  local replayAgain = suppliesC.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 9})
  assertEqual(serialize(replayAgain), serialize(secondDay), "次日重发返回次日首次回执")
end

-- ============ 场景 4：多日签到——64 位 uid 堆累加不截断、新堆合法 ============
do
  local storeD, suppliesD = newHarness("supplies-sign-multi")
  suppliesD.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  now = now + 86400
  local rsp2 = suppliesD.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 2})
  assertEqual(rsp2.signInAct.curDay, 2, "跨日 curDay=2（isTodaySignIn 自动复位）")
  assertEqual(#rsp2.rewards, 2, "次日两项奖励")
  assertEqual(rsp2.rewards[1].itemId, RECHARGE, "次日奖励充值钻石")
  assertEqual(rsp2.rewards[1].count, 4, "充值钻石 4")
  assertEqual(rsp2.rewards[1].uid, UID_BIG, "64 位 uid 堆累加不截断")
  assertEqual(rsp2.rewards[2].itemId, CARD_EXP_ITEM, "次日奖励卡牌经验道具")
  assertEqual(rsp2.rewards[2].uid, 100001, "新堆分配 nextItemUid")
  local profile = storeD.load()
  local big = findStack(profile, RECHARGE)
  assertEqual(big.itemUid, UID_BIG, "64 位 itemUid 落盘不截断")
  assertEqual(big.count, 5, "充值钻石 1+4 入账")
  local fresh = findStack(profile, CARD_EXP_ITEM)
  assertEqual(fresh.itemUid, 100001, "新堆 itemUid")
  assertEqual(fresh.uin, 10001, "新堆 uin 合法")
  assertEqual(fresh.count, 10000, "新堆数量")
  assertEqual(fresh.expireStamp, 0, "新堆不过期")
  local storeD2, suppliesD2 = newHarness("supplies-sign-biguid", {nextItemUid = UID_BIG2})
  suppliesD2.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  now = now + 86400
  local rspBig = suppliesD2.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 2})
  assertEqual(rspBig.rewards[2].uid, UID_BIG2 + 1, "nextItemUid 超 2^53 新堆 uid 不截断")
  assertEqual(findStack(storeD2.load(), CARD_EXP_ITEM).itemUid, UID_BIG2 + 1, "落盘新堆 uid 不截断")
end

-- ============ 场景 5：05:00 日界——04:59 与 05:00 属不同签到日 ============
do
  local storeE, suppliesE = newHarness("supplies-sign-boundary")
  at(4, 59)
  local rsp1 = suppliesE.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  assertEqual(rsp1.signInAct.curDay, 1, "04:59 属前一签到日可签")
  at(5, 0)
  local rsp2 = suppliesE.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 2})
  assertEqual(rsp2.signInAct.curDay, 2, "05:00 进入新签到日可再签")
  expectRejected(storeE, function()
    suppliesE.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 3})
  end, "05:00 后当日已签拒绝")
end

-- ============ 场景 6：九天签完与真实归档完成态（curDay=9） ============
do
  local storeF, suppliesF = newHarness("supplies-sign-full")
  for day = 1, 9 do
    local rsp = suppliesF.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = day})
    assertEqual(rsp.signInAct.curDay, day, "第 " .. day .. " 天签到")
    now = now + 86400
  end
  local profile = storeF.load()
  assertEqual(findSignEntry(profile, 70060410).curDay, 9, "九天全部签完")
  assertEqual(itemCountById(profile, SIGN_BADGE), 10, "第九天 21100001 入账")
  local err = expectRejected(storeF, function()
    suppliesF.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 10})
  end, "第九天后拒绝再签")
  assertTrue(err:find("签") ~= nil, "错误需指明签到：" .. err)

  -- 真实归档 GetActivityAllRsp.pb：curDay=9、endStamp 缺省（常驻），直接拒绝而不是重发奖励
  local storeF2, suppliesF2 = newHarness("supplies-sign-archived", {
    activityAll = {
      signInAct = {{baseInfo = {activityId = 70060410}, curDay = 9}},
      stageAct = {},
      turnAct = {},
    },
  })
  local err2 = expectRejected(storeF2, function()
    suppliesF2.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  end, "归档完成态拒绝再签")
  assertTrue(err2:find("签") ~= nil, "错误需指明签到：" .. err2)
  assertEqual(itemCountById(storeF2.load(), DIAMOND), 100, "归档完成态不发奖励")
end

-- ============ 场景 7：非法输入与未知活动——整体回滚 ============
do
  local storeG, suppliesG = newHarness("supplies-sign-invalid")
  expectRejected(storeG, function()
    suppliesG.handlers.ActivitySignInReq({activityId = 99999999}, {sequence = 1})
  end, "未知活动 ID 拒绝")
  expectRejected(storeG, function()
    suppliesG.handlers.ActivitySignInReq({activityId = "70060410"}, {sequence = 2})
  end, "字符串 activityId 拒绝")
  local badIds = {0, -1, 1.5, true}
  for index, bad in ipairs(badIds) do
    expectRejected(storeG, function()
      suppliesG.handlers.ActivitySignInReq({activityId = bad}, {sequence = 10 + index})
    end, "非法 activityId " .. tostring(bad) .. " 拒绝")
  end
  expectRejected(storeG, function()
    suppliesG.handlers.ActivitySignInReq(nil, {sequence = 20})
  end, "空签到消息拒绝")
  expectRejected(storeG, function()
    suppliesG.handlers.ActivitySignInReq({}, {sequence = 21})
  end, "缺 activityId 拒绝")
  expectRejected(storeG, function()
    suppliesG.handlers.ActivitySignInReq({activityId = 70060410}, nil)
  end, "缺 head 拒绝")
  local errSeq = expectRejected(storeG, function()
    suppliesG.handlers.ActivitySignInReq({activityId = 70060410}, {})
  end, "缺 sequence 拒绝")
  assertTrue(errSeq:find("sequence") ~= nil, "错误需指明 sequence：" .. errSeq)

  -- signInAct 存在但 BaseActivity 缺配置 / 非签到活动 / CheckIn 缺行
  local storeG2, suppliesG2 = newHarness("supplies-sign-noconfig", {
    activityAll = {
      signInAct = {
        {baseInfo = {activityId = 70060499}, curDay = 0, isTodaySignIn = false},
        {baseInfo = {activityId = 70060412}, curDay = 0, isTodaySignIn = false},
        {baseInfo = {activityId = 70990004}, curDay = 0, isTodaySignIn = false},
      },
    },
  })
  local errConf = expectRejected(storeG2, function()
    suppliesG2.handlers.ActivitySignInReq({activityId = 70060499}, {sequence = 1})
  end, "缺 BaseActivity 拒绝而不是猜奖励")
  assertTrue(errConf:find("BaseActivity") ~= nil, "错误需指明缺配置：" .. errConf)
  local errType = expectRejected(storeG2, function()
    suppliesG2.handlers.ActivitySignInReq({activityId = 70060412}, {sequence = 2})
  end, "非签到活动（真实搜查活动 type=10123）拒绝")
  assertTrue(errType:find("签到") ~= nil, "错误需指明非签到活动：" .. errType)
  local errRows = expectRejected(storeG2, function()
    suppliesG2.handlers.ActivitySignInReq({activityId = 70990004}, {sequence = 3})
  end, "BaseActivityCheckIn 缺 type=93 行拒绝")
  assertTrue(errRows:find("BaseActivityCheckIn") ~= nil, "错误需指明缺行：" .. errRows)
  assertEqual(findSignEntry(storeG2.load(), 70060499).curDay, 0, "拒绝后 curDay 不变")

  -- 不支持 tupleType=2 的奖励：明确拒绝且整体回滚
  local storeG3, suppliesG3 = newHarness("supplies-sign-card", {
    activityAll = {
      signInAct = {{baseInfo = {activityId = 70990002}, curDay = 0, isTodaySignIn = false}},
    },
  })
  local errCard = expectRejected(storeG3, function()
    suppliesG3.handlers.ActivitySignInReq({activityId = 70990002}, {sequence = 1})
  end, "卡牌奖励明确拒绝而不是错发")
  assertTrue(errCard:find("奖励类型") ~= nil, "错误需指明奖励类型：" .. errCard)
  assertEqual(findSignEntry(storeG3.load(), 70990002).curDay, 0, "拒绝后 curDay 不变")
  assertEqual(storeG3.load().itemsDirty, nil, "拒绝后 itemsDirty 不置位")

  -- 存档缺 activityAll：明确报错不伪造活动
  local storeG4, suppliesG4 = newHarness("supplies-sign-noact", {noActivity = true})
  local errNoAct = expectRejected(storeG4, function()
    suppliesG4.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  end, "无存档活动数据拒绝")
  assertTrue(errNoAct:find("活动") ~= nil, "错误需指明活动数据：" .. errNoAct)
end

-- ============ 场景 8：常驻/已结束/未开始——本地历史标记不伪装在线 ============
do
  local storeH, suppliesH = newHarness("supplies-sign-ended", {
    activityAll = {
      signInAct = {
        {baseInfo = {activityId = 70060410, startStamp = 100, endStamp = START - 10}, curDay = 3},
      },
    },
  })
  local err = expectRejected(storeH, function()
    suppliesH.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  end, "已结束活动拒绝")
  assertTrue(err:find("结束") ~= nil, "错误需指明已结束：" .. err)
  assertTrue(err:find("历史") ~= nil or err:find("本地") ~= nil, "错误需标记本地历史而非在线：" .. err)
  assertEqual(findSignEntry(storeH.load(), 70060410).curDay, 3, "已结束活动 curDay 不变")

  local storeH2, suppliesH2 = newHarness("supplies-sign-future", {
    activityAll = {
      signInAct = {
        {baseInfo = {activityId = 70060410, startStamp = START + 10000, endStamp = 0}, curDay = 0},
      },
    },
  })
  local err2 = expectRejected(storeH2, function()
    suppliesH2.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  end, "未开始活动拒绝")
  assertTrue(err2:find("未开始") ~= nil, "错误需指明未开始：" .. err2)

  -- endStamp=0 常驻可签（主流程已覆盖，此处显式断言归档缺省 endStamp 也可签）
  local storeH3, suppliesH3 = newHarness("supplies-sign-resident")
  local rsp = suppliesH3.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  assertEqual(rsp.signInAct.curDay, 1, "endStamp 缺省（=0）常驻活动可签")
end

-- ============ 场景 9：角色经验按真实规则入账、公会经验不入账不展示 ============
do
  local storeI, suppliesI = newHarness("supplies-sign-roleexp", {
    activityAll = {
      signInAct = {{baseInfo = {activityId = 70990001}, curDay = 0, isTodaySignIn = false}},
    },
  })
  local rsp = suppliesI.handlers.ActivitySignInReq({activityId = 70990001}, {sequence = 1})
  assertEqual(#rsp.rewards, 1, "角色经验展示一条")
  assertEqual(rsp.rewards[1].itemId, ROLE_EXP, "展示角色经验")
  assertEqual(rsp.rewards[1].count, 300, "经验 300")
  assertEqual(rsp.rewards[1].uid, 0, "经验无背包堆 uid=0")
  local profile = storeI.load()
  assertEqual(profile.actor.level, 22, "经验 300 超 BasePlayerLevelUp[21].next_exp=245 升到 22")
  assertEqual(profile.actor.exp, 55, "剩余经验 55")
  assertEqual(findStack(profile, ROLE_EXP), nil, "角色经验不进背包")
  assertEqual(profile.itemsDirty, nil, "无背包变化不置 itemsDirty")

  local storeI2, suppliesI2 = newHarness("supplies-sign-guildexp", {
    activityAll = {
      signInAct = {{baseInfo = {activityId = 70990003}, curDay = 0, isTodaySignIn = false}},
    },
  })
  local rsp2 = suppliesI2.handlers.ActivitySignInReq({activityId = 70990003}, {sequence = 1})
  assertEqual(#rsp2.rewards, 1, "公会经验不展示")
  assertEqual(rsp2.rewards[1].itemId, COIN, "仅展示金币")
  local profile2 = storeI2.load()
  assertEqual(itemCountById(profile2, COIN), 150, "金币 50+100 入账")
  assertEqual(findStack(profile2, GUILD_EXP), nil, "离线无公会，公会经验不入账")
end

-- ============ 场景 10：公会 7 天补给签到——首日、当日重复、周期滚动 ============
do
  local storeJ, suppliesJ = newHarness("supplies-guild")
  local revision0 = storeJ.revision()
  local rsp = suppliesJ.handlers.ActorSignInReq({}, {sequence = 1})
  assertEqual(storeJ.revision(), revision0 + 1, "公会签到落盘一次")
  local allowed = {signStat = true, isTodaySignIn = true, reward = true, allDay = true}
  for key in pairs(rsp) do
    assertTrue(allowed[key], "公会签到回执出现协议外字段：" .. tostring(key))
  end
  assertEqual(rsp.signStat, 10001, "signStat=cycle*10000+(day-1)：1*10000+1")
  assertEqual(rsp.isTodaySignIn, true, "isTodaySignIn=true")
  assertEqual(rsp.allDay, 1, "allDay 累计 1")
  assertEqual(rsp.reward.tupleType, 1, "reward 为单个 ItemTuple")
  assertEqual(rsp.reward.itemId, COIN, "第 1 天奖励金币")
  assertEqual(rsp.reward.count, 2000, "第 1 天金币 2000")
  assertEqual(rsp.reward.uid, 6002, "并入金币堆 uid")
  local profile = storeJ.load()
  assertEqual(profile.actorSignIn.signStat, 10001, "存档 signStat=10001")
  assertEqual(profile.actorSignIn.isTodaySignIn, true, "存档 isTodaySignIn")
  assertEqual(profile.actorSignIn.allDay, 1, "存档 allDay")
  assertEqual(profile.actorSignInDirty, true, "置 actorSignInDirty")
  assertEqual(profile.itemsDirty, true, "置 itemsDirty")
  assertEqual(itemCountById(profile, COIN), 2050, "金币 50+2000")

  local err = expectRejected(storeJ, function()
    suppliesJ.handlers.ActorSignInReq({}, {sequence = 2})
  end, "当日重复公会签到拒绝")
  assertTrue(err:find("已签") ~= nil or err:find("今日") ~= nil, "错误需指明已签到：" .. err)
  local suppliesJ2 = suppliesModule.new(storeJ, 2, clock)
  expectRejected(storeJ, function()
    suppliesJ2.handlers.ActorSignInReq({}, {sequence = 1})
  end, "新 session 同日公会签到不得重复发")

  -- 第 2..7 天
  local expected = {
    {itemId = CARD_EXP_ITEM, count = 2500},
    {itemId = COIN, count = 3000},
    {itemId = GUILD_TOKEN, count = 40},
    {itemId = COIN, count = 4000},
    {itemId = CARD_EXP_ITEM, count = 2500},
    {itemId = GUILD_TOKEN2, count = 2},
  }
  for day = 2, 7 do
    now = now + 86400
    local rspDay = suppliesJ.handlers.ActorSignInReq({}, {sequence = 10 + day})
    assertEqual(rspDay.reward.itemId, expected[day - 1].itemId, "第 " .. day .. " 天奖励物品")
    assertEqual(rspDay.reward.count, expected[day - 1].count, "第 " .. day .. " 天奖励数量")
    assertEqual(rspDay.signStat, 10000 + day - 1 + 1, "第 " .. day .. " 天 signStat")
    assertEqual(rspDay.allDay, day, "第 " .. day .. " 天 allDay")
  end
  assertEqual(itemCountById(storeJ.load(), COIN), 50 + 2000 + 3000 + 4000, "周期金币累计")
  assertEqual(itemCountById(storeJ.load(), GUILD_TOKEN2), 2, "第 7 天 21000202 入账")

  -- 第 8 天：周期滚动 cycle=2，奖励按 BaseActivitySignIn[70060101] 第 1 天
  now = now + 86400
  local rsp8 = suppliesJ.handlers.ActorSignInReq({}, {sequence = 100})
  assertEqual(rsp8.signStat, 20001, "第 8 天进入 cycle=2 day=1")
  assertEqual(rsp8.allDay, 8, "allDay 跨周期累计")
  assertEqual(rsp8.reward.itemId, COIN, "新周期第 1 天奖励金币")
  assertEqual(rsp8.reward.count, 2000, "新周期第 1 天 2000")
end

-- ============ 场景 10b：公会签到本地模拟初始化与无效存档 ============
do
  -- 无存档 actorSignIn 时初始化为真实新档状态（signStat=10000）再签
  local storeK, suppliesK = newHarness("supplies-guild-init", {noActorSignIn = true})
  local syncChanged = suppliesK.sync_time()
  assertEqual(storeK.load().actorSignIn, nil, "sync_time 不凭空伪造公会签到状态")
  local _ = syncChanged
  local rsp = suppliesK.handlers.ActorSignInReq({}, {sequence = 1})
  assertEqual(rsp.signStat, 10001, "本地模拟从 cycle=1 day=1 开始")
  assertEqual(rsp.allDay, 1, "本地模拟 allDay 从 0 累计")
  local profile = storeK.load()
  assertEqual(profile.actorSignIn.signStat, 10001, "初始化后落盘")
  assertEqual(profile.actorSignInDirty, true, "初始化签到置 actorSignInDirty")

  local storeK2, suppliesK2 = newHarness("supplies-guild-zero", {actorSignIn = {signStat = 0}})
  local err = expectRejected(storeK2, function()
    suppliesK2.handlers.ActorSignInReq({}, {sequence = 1})
  end, "signStat=0 无效存档拒绝而不是猜")
  assertTrue(err:find("signStat") ~= nil or err:find("存档") ~= nil, "错误需指明存档：" .. err)

  local storeK3, suppliesK3 = newHarness("supplies-guild-bad", {actorSignIn = {signStat = 10008}})
  expectRejected(storeK3, function()
    suppliesK3.handlers.ActorSignInReq({}, {sequence = 1})
  end, "signStat 周期内天数 >7 无效存档拒绝")

  local storeK4, suppliesK4 = newHarness("supplies-guild-nostat", {actorSignIn = {isTodaySignIn = false}})
  expectRejected(storeK4, function()
    suppliesK4.handlers.ActorSignInReq({}, {sequence = 1})
  end, "缺 signStat 拒绝而不是猜")
end

-- ============ 场景 10c：公会签到重发与重启 ============
do
  local storeL, suppliesL = newHarness("supplies-guild-idem", {session = 1})
  local first = suppliesL.handlers.ActorSignInReq({}, {sequence = 7})
  local revisionAfter = storeL.revision()
  local replay = suppliesL.handlers.ActorSignInReq({}, {sequence = 7})
  assertEqual(serialize(replay), serialize(first), "同会话重发返回首次完整回执")
  assertEqual(storeL.revision(), revisionAfter, "重发不推进版本")
  assertEqual(itemCountById(storeL.load(), COIN), 2050, "重发不重复入账")

  -- 重启：同会话重发放回执，新 session 当日拒绝
  local storeL2 = profileModule.new_store("supplies-guild-idem")
  local suppliesL2 = suppliesModule.new(storeL2, 1, clock)
  local replayAfterRestart = suppliesL2.handlers.ActorSignInReq({}, {sequence = 7})
  assertEqual(serialize(replayAfterRestart), serialize(first), "重启后同会话重发返回首次回执")
  assertEqual(storeL2.revision(), revisionAfter, "重启后重发不推进版本")
  local suppliesL3 = suppliesModule.new(storeL2, 2, clock)
  expectRejected(storeL2, function()
    suppliesL3.handlers.ActorSignInReq({}, {sequence = 7})
  end, "重启后新 session 同日不得重复发")
  assertEqual(itemCountById(storeL2.load(), COIN), 2050, "重启后不重发奖励")
  now = now + 86400
  local rsp2 = suppliesL3.handlers.ActorSignInReq({}, {sequence = 8})
  assertEqual(rsp2.signStat, 10002, "重启后跨日正常签第 2 天")
end

-- ============ 场景 11：体力补给——窗口内免费领取 ============
do
  local storeM, suppliesM = newHarness("supplies-vit-window")
  at(8, 0)
  local revision0 = storeM.revision()
  local rsp = suppliesM.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  assertEqual(storeM.revision(), revision0 + 1, "领取落盘一次")
  local allowed = {reward = true, rewarded = true}
  for key in pairs(rsp) do
    assertTrue(allowed[key], "补给回执出现协议外字段：" .. tostring(key))
  end
  assertEqual(#rsp.reward, 1, "单项奖励")
  local drop = rsp.reward[1]
  assertEqual(drop.item.tupleType, 1, "DropTuple.item.tupleType=ITEM")
  assertEqual(drop.item.itemId, ENERGY, "奖励体力")
  assertEqual(drop.item.count, 60, "时段补给 60 体")
  assertEqual(drop.item.uid, 6003, "并入体力堆 uid")
  assertEqual(type(drop.changeItem), "table", "DropTuple.changeItem 为表")
  assertEqual(#drop.changeItem, 0, "无变换物")
  assertEqual(drop.isNew, false, "非新获得")
  assertEqual(serialize(rsp.rewarded), serialize({70073101}), "rewarded 含已领 ID")
  local profile = storeM.load()
  assertEqual(itemCountById(profile, ENERGY), 160, "体力 100+60")
  assertEqual(profile.supplyDirty, true, "置 supplyDirty")
  assertEqual(profile.itemsDirty, true, "置 itemsDirty")
  assertEqual(serialize(profile.supply.rewarded), serialize({70073101}), "存档 supply.rewarded")

  local err = expectRejected(storeM, function()
    suppliesM.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 2})
  end, "重复领取拒绝")
  assertTrue(err:find("已领") ~= nil, "错误需指明已领取：" .. err)
  local suppliesM2 = suppliesModule.new(storeM, 2, clock)
  expectRejected(storeM, function()
    suppliesM2.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  end, "新 session 同奖励日不得重复领")
  assertEqual(itemCountById(storeM.load(), ENERGY), 160, "重复领取不加体力")
end

-- ============ 场景 11b：窗口边界——07:00 开领、05:00 整既不领也不可补 ============
do
  local storeN, suppliesN = newHarness("supplies-vit-edge")
  at(6, 59)
  expectRejected(storeN, function()
    suppliesN.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  end, "06:59 未到窗口且未补领拒绝")
  at(7, 0)
  local rsp = suppliesN.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 2})
  assertEqual(rsp.reward[1].item.count, 60, "07:00 整进入窗口免费领")
  assertEqual(itemCountById(storeN.load(), ENERGY), 160, "体力入账")

  local storeN2, suppliesN2 = newHarness("supplies-vit-edge2")
  at(4, 59)
  local rspEarly = suppliesN2.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  assertEqual(rspEarly.reward[1].item.count, 60, "04:59 在 0000:0500 段免费领")
  local storeN3, suppliesN3 = newHarness("supplies-vit-edge3")
  at(5, 0)
  expectRejected(storeN3, function()
    suppliesN3.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  end, "05:00 整窗口关闭且不算错过，免费拒绝")
  expectRejected(storeN3, function()
    suppliesN3.handlers.RewardSupplyReq({rewardId = 70073101, isRedeem = true}, {sequence = 2})
  end, "05:00 整也不算错过时段，补领同样拒绝")
  assertEqual(itemCountById(storeN3.load(), ENERGY), 100, "边界拒绝后体力不变")
end

-- ============ 场景 12：错过时段补领——扣绑定钻石、不免费、余额不足整体回滚 ============
do
  local storeO, suppliesO = newHarness("supplies-vit-redeem")
  at(6, 0)
  local errFree = expectRejected(storeO, function()
    suppliesO.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  end, "错过时段不免费补领")
  assertTrue(errFree:find("补领") ~= nil or errFree:find("时段") ~= nil, "错误需指明时段/补领：" .. errFree)
  assertEqual(itemCountById(storeO.load(), ENERGY), 100, "免费补领被拒绝体力不变")
  local rsp = suppliesO.handlers.RewardSupplyReq({rewardId = 70073101, isRedeem = true}, {sequence = 2})
  assertEqual(rsp.reward[1].item.count, 60, "补领仍发 60 体")
  assertEqual(serialize(rsp.rewarded), serialize({70073101}), "补领后 rewarded")
  local profile = storeO.load()
  assertEqual(itemCountById(profile, ENERGY), 160, "补领体力入账")
  assertEqual(itemCountById(profile, DIAMOND), 80, "按 extra_cost 扣绑定钻石 20")
  expectRejected(storeO, function()
    suppliesO.handlers.RewardSupplyReq({rewardId = 70073101, isRedeem = true}, {sequence = 3})
  end, "补领后不得重复领取")

  -- 余额不足整体回滚
  local poorItems = defaultItems()
  poorItems[1].count = 10
  local storeO2, suppliesO2 = newHarness("supplies-vit-poor", {items = poorItems})
  at(6, 0)
  local errPoor = expectRejected(storeO2, function()
    suppliesO2.handlers.RewardSupplyReq({rewardId = 70073101, isRedeem = true}, {sequence = 1})
  end, "钻石不足补领拒绝")
  assertTrue(errPoor:find("余额不足") ~= nil, "错误需指明余额不足：" .. errPoor)
  local profile2 = storeO2.load()
  assertEqual(itemCountById(profile2, DIAMOND), 10, "余额不足钻石不扣")
  assertEqual(itemCountById(profile2, ENERGY), 100, "余额不足体力不发")
  assertEqual(profile2.supply.rewarded, nil, "余额不足 rewarded 不变")

  -- 窗口内带 isRedeem=true 仍免费（不扣钻）
  local storeO3, suppliesO3 = newHarness("supplies-vit-redeem-inwindow")
  at(8, 0)
  suppliesO3.handlers.RewardSupplyReq({rewardId = 70073101, isRedeem = true}, {sequence = 1})
  assertEqual(itemCountById(storeO3.load(), DIAMOND), 100, "窗口内领取不扣钻")

  -- 补领消耗非法（tupleType=2）：明确拒绝
  local storeO4, suppliesO4 = newHarness("supplies-vit-badcost")
  at(6, 0)
  withSyntheticVitGet(function()
    local errCost = expectRejected(storeO4, function()
      suppliesO4.handlers.RewardSupplyReq({rewardId = 70073999, isRedeem = true}, {sequence = 1})
    end, "补领消耗非普通物品拒绝")
    assertTrue(errCost:find("消耗") ~= nil, "错误需指明消耗：" .. errCost)
  end)
  assertEqual(itemCountById(storeO4.load(), ENERGY), 100, "拒绝后体力不变")
end

-- ============ 场景 12b：rewardId=0 一键领取全部在窗口补给 ============
do
  local storeP, suppliesP = newHarness("supplies-vit-all")
  at(8, 0)
  local rsp = suppliesP.handlers.RewardSupplyReq({rewardId = 0}, {sequence = 1})
  assertEqual(#rsp.reward, 1, "08:00 仅 70073101 在窗口")
  assertEqual(serialize(rsp.rewarded), serialize({70073101}), "rewarded 一键领取结果")
  at(22, 0)
  local storeP2, suppliesP2 = newHarness("supplies-vit-all2")
  at(22, 0)
  local rsp2 = suppliesP2.handlers.RewardSupplyReq({rewardId = 0}, {sequence = 1})
  assertEqual(#rsp2.reward, 1, "四项体力合并为一个 DropTuple")
  assertEqual(rsp2.reward[1].item.count, 240, "22:00 四项各 60 合并 240")
  assertEqual(serialize(rsp2.rewarded),
    serialize({70073101, 70073102, 70073103, 70073104}), "rewarded 按 ID 顺序")
  assertEqual(itemCountById(storeP2.load(), ENERGY), 340, "体力 100+240")
  expectRejected(storeP2, function()
    suppliesP2.handlers.RewardSupplyReq({rewardId = 0}, {sequence = 2})
  end, "一键领取后重复拒绝")

  local storeP3, suppliesP3 = newHarness("supplies-vit-none")
  at(6, 0)
  local errNone = expectRejected(storeP3, function()
    suppliesP3.handlers.RewardSupplyReq({rewardId = 0}, {sequence = 1})
  end, "无在窗口补给时 rewardId=0 拒绝")
  assertTrue(errNone:find("可领") ~= nil or errNone:find("时段") ~= nil, "错误需指明无可领：" .. errNone)
  expectRejected(storeP3, function()
    suppliesP3.handlers.RewardSupplyReq({rewardId = 0, isRedeem = true}, {sequence = 2})
  end, "rewardId=0 不支持补领")
end

-- ============ 场景 13：体力溢出上限 BaseFixed[70010003]=1650 ============
do
  local nearItems = defaultItems()
  nearItems[3].count = 1590
  local storeQ, suppliesQ = newHarness("supplies-vit-overflow", {items = nearItems})
  at(8, 0)
  local rsp = suppliesQ.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  assertEqual(rsp.reward[1].item.count, 60, "1590+60=1650 恰好到顶可领")
  assertEqual(itemCountById(storeQ.load(), ENERGY), 1650, "体力 1650")
  local err = expectRejected(storeQ, function()
    suppliesQ.handlers.RewardSupplyReq({rewardId = 70073102, isRedeem = true}, {sequence = 2})
  end, "1650+60 超上限拒绝")
  assertTrue(err:find("溢出") ~= nil or err:find("上限") ~= nil, "错误需指明溢出上限：" .. err)
  assertEqual(itemCountById(storeQ.load(), ENERGY), 1650, "溢出拒绝体力不变")
  assertEqual(itemCountById(storeQ.load(), DIAMOND), 100, "溢出拒绝钻石不扣")
  assertEqual(serialize(storeQ.load().supply.rewarded), serialize({70073101}), "溢出拒绝 rewarded 不变")

  local overItems = defaultItems()
  overItems[3].count = 1600
  local storeQ2, suppliesQ2 = newHarness("supplies-vit-overflow2", {items = overItems})
  at(8, 0)
  expectRejected(storeQ2, function()
    suppliesQ2.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  end, "1600+60=1660 超 1650 拒绝")
  assertEqual(itemCountById(storeQ2.load(), ENERGY), 1600, "溢出拒绝体力不变")
  assertEqual(storeQ2.load().supply.rewarded, nil, "溢出拒绝 rewarded 不变")
end

-- ============ 场景 14：补给非法输入与缺配置 ============
do
  local storeR, suppliesR = newHarness("supplies-vit-invalid")
  at(8, 0)
  expectRejected(storeR, function()
    suppliesR.handlers.RewardSupplyReq({rewardId = 99999999}, {sequence = 1})
  end, "未知 rewardId 拒绝")
  expectRejected(storeR, function()
    suppliesR.handlers.RewardSupplyReq({rewardId = "70073101"}, {sequence = 2})
  end, "字符串 rewardId 拒绝")
  local badIds = {-1, 1.5, true}
  for index, bad in ipairs(badIds) do
    expectRejected(storeR, function()
      suppliesR.handlers.RewardSupplyReq({rewardId = bad}, {sequence = 10 + index})
    end, "非法 rewardId " .. tostring(bad) .. " 拒绝")
  end
  expectRejected(storeR, function()
    suppliesR.handlers.RewardSupplyReq(nil, {sequence = 20})
  end, "空补给消息拒绝")
  expectRejected(storeR, function()
    suppliesR.handlers.RewardSupplyReq({}, {sequence = 21})
  end, "缺 rewardId 拒绝")
  expectRejected(storeR, function()
    suppliesR.handlers.RewardSupplyReq({rewardId = 70073101, isRedeem = "yes"}, {sequence = 22})
  end, "isRedeem 非布尔拒绝")
  expectRejected(storeR, function()
    suppliesR.handlers.RewardSupplyReq({rewardId = 70073101}, nil)
  end, "缺 head 拒绝")
  local errSeq = expectRejected(storeR, function()
    suppliesR.handlers.RewardSupplyReq({rewardId = 70073101}, {})
  end, "缺 sequence 拒绝")
  assertTrue(errSeq:find("sequence") ~= nil, "错误需指明 sequence：" .. errSeq)

  withSyntheticVitGet(function()
    local errTime = expectRejected(storeR, function()
      suppliesR.handlers.RewardSupplyReq({rewardId = 70073998}, {sequence = 30})
    end, "时段无法解析拒绝而不是猜")
    assertTrue(errTime:find("时段") ~= nil, "错误需指明时段：" .. errTime)
  end)

  local storeR2, suppliesR2 = newHarness("supplies-vit-notable")
  at(8, 0)
  local originalGetConfig0 = TableData.GetConfig
  TableData.GetConfig = function(id, tableName)
    if tableName == "BaseActivityVitGet" then return nil end
    return originalGetConfig0(id, tableName)
  end
  local okTable = pcall(function()
    suppliesR2.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  end)
  TableData.GetConfig = originalGetConfig0
  assertEqual(okTable, false, "缺 BaseActivityVitGet 拒绝而不是写死")
  assertEqual(itemCountById(storeR2.load(), ENERGY), 100, "缺配置体力不变")

  local storeR3, suppliesR3 = newHarness("supplies-vit-nofixed")
  at(8, 0)
  local originalGetConfig = TableData.GetConfig
  TableData.GetConfig = function(id, tableName)
    if tableName == "BaseFixed" and id == 70010003 then return nil end
    return originalGetConfig(id, tableName)
  end
  local okFixed = pcall(function()
    suppliesR3.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  end)
  TableData.GetConfig = originalGetConfig
  assertEqual(okFixed, false, "缺 BaseFixed 70010003 拒绝而不是猜上限")
  assertEqual(itemCountById(storeR3.load(), ENERGY), 100, "缺配置体力不变")

  local storeR4, suppliesR4 = newHarness("supplies-vit-noitem")
  at(8, 0)
  local originalGetConfig2 = TableData.GetConfig
  TableData.GetConfig = function(id, tableName)
    if tableName == "BaseItem" then return nil end
    return originalGetConfig2(id, tableName)
  end
  local okItem = pcall(function()
    suppliesR4.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  end)
  TableData.GetConfig = originalGetConfig2
  assertEqual(okItem, false, "缺 BaseItem 拒绝而不是盲发")
  assertEqual(itemCountById(storeR4.load(), ENERGY), 100, "缺配置体力不变")
end

-- ============ 场景 15：补给跨日重置与重启 ============
do
  local storeS, suppliesS = newHarness("supplies-vit-daily", {session = 1})
  at(8, 0)
  local first = suppliesS.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  assertEqual(serialize(first.rewarded), serialize({70073101}), "首日领取")

  -- 重启：同会话重发放回执；新 session 当日拒绝；跨日重置后可再领
  local storeS2 = profileModule.new_store("supplies-vit-daily")
  local suppliesS2 = suppliesModule.new(storeS2, 1, clock)
  local revisionBefore = storeS2.revision()
  local replay = suppliesS2.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  assertEqual(serialize(replay), serialize(first), "重启后同会话重发返回首次回执")
  assertEqual(storeS2.revision(), revisionBefore, "重启后重发不推进版本")
  assertEqual(itemCountById(storeS2.load(), ENERGY), 160, "重启后重发不加体力")
  local suppliesS3 = suppliesModule.new(storeS2, 2, clock)
  expectRejected(storeS2, function()
    suppliesS3.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 1})
  end, "重启后新 session 同奖励日不得重复领")

  now = now + 86400
  local rspDay2 = suppliesS3.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 2})
  assertEqual(rspDay2.reward[1].item.count, 60, "跨日重置后可再领")
  assertEqual(serialize(rspDay2.rewarded), serialize({70073101}), "跨日 rewarded 重新计数")
  assertEqual(itemCountById(storeS2.load(), ENERGY), 220, "两日各领一次")
end

-- ============ 场景 16：sync_time 跨日复位与空档不伪造 ============
do
  local storeT, suppliesT = newHarness("supplies-sync")
  suppliesT.handlers.ActivitySignInReq({activityId = 70060410}, {sequence = 1})
  suppliesT.handlers.ActorSignInReq({}, {sequence = 2})
  at(8, 0)
  local _ = suppliesT.handlers.RewardSupplyReq({rewardId = 70073101}, {sequence = 3})
  local profile1 = storeT.load()
  assertEqual(findSignEntry(profile1, 70060410).isTodaySignIn, true, "当日报 activity 已签")
  assertEqual(profile1.actorSignIn.isTodaySignIn, true, "当日公会已签")
  assertEqual(serialize(profile1.supply.rewarded), serialize({70073101}), "当日补给已领")

  now = now + 86400
  local revisionBefore = storeT.revision()
  local changed = suppliesT.sync_time()
  assertEqual(changed, true, "跨日 sync_time 有变更")
  assertEqual(storeT.revision(), revisionBefore + 1, "跨日复位落盘一次")
  local profile2 = storeT.load()
  assertEqual(findSignEntry(profile2, 70060410).isTodaySignIn, false, "跨日活动签到复位")
  assertEqual(findSignEntry(profile2, 70060410).curDay, 1, "复位不清 curDay")
  assertEqual(profile2.actorSignIn.isTodaySignIn, false, "跨日公会签到复位")
  assertEqual(profile2.actorSignIn.signStat, 10001, "复位不动 signStat")
  assertEqual(#(profile2.supply.rewarded or {}), 0, "跨日 rewarded 清空")
  assertEqual(profile2.activityDirty, true, "复位保留 activityDirty")
  assertEqual(profile2.actorSignInDirty, true, "复位保留 actorSignInDirty")
  assertEqual(profile2.supplyDirty, true, "复位保留 supplyDirty")
  local revisionAfter = storeT.revision()
  local changedAgain = suppliesT.sync_time()
  assertEqual(changedAgain, false, "同日重复 sync_time 无变更")
  assertEqual(storeT.revision(), revisionAfter, "无变更不写存档")

  -- 完整 7 天后 sync_time 滚动周期（首见先记录日键保留状态，跨日才滚动）
  local storeT2, suppliesT2 = newHarness("supplies-sync-cycle", {
    actorSignIn = {signStat = 10007, isTodaySignIn = true, allDay = 7},
  })
  suppliesT2.sync_time()
  assertEqual(storeT2.load().actorSignIn.signStat, 10007, "首见保留归档状态不擅自滚动")
  now = now + 86400
  suppliesT2.sync_time()
  local profile3 = storeT2.load()
  assertEqual(profile3.actorSignIn.signStat, 20000, "满 7 天跨日滚动到 cycle=2 day 0")
  assertEqual(profile3.actorSignIn.isTodaySignIn, false, "滚动后当日可签")
  local rsp = suppliesT2.handlers.ActorSignInReq({}, {sequence = 1})
  assertEqual(rsp.signStat, 20001, "新周期第 1 天")
  assertEqual(rsp.allDay, 8, "allDay 继续累计")

  -- 无状态存档 sync_time 不伪造、不写盘
  local storeT3, suppliesT3 = newHarness("supplies-sync-empty",
    {noActivity = true, noActorSignIn = true, noSupply = true})
  local revisionEmpty = storeT3.revision()
  local changedEmpty = suppliesT3.sync_time()
  assertEqual(changedEmpty, false, "无状态 sync_time 无变更")
  assertEqual(storeT3.revision(), revisionEmpty, "无状态不写盘")
  local profile4 = storeT3.load()
  assertEqual(profile4.actorSignIn, nil, "不伪造公会签到")
  assertEqual(profile4.supply, nil, "不伪造补给")
  assertEqual(profile4.activityAll, nil, "不伪造活动")
end

-- ============ 场景 17：session 规则（与 Energy/Tasks 一致） ============
do
  local storeU = newHarness("supplies-session-bad")
  local badSessions = {0, -2, 1.5, "2", true}
  for index, bad in ipairs(badSessions) do
    local err = expectRejected(storeU, function()
      return suppliesModule.new(storeU, bad, clock)
    end, "非法 session " .. tostring(bad) .. " 拒绝")
    if index == 1 then
      assertTrue(err:find("session") ~= nil, "错误需指明 session：" .. err)
    end
  end
  do
    local p = storeU.load()
    p.transactionSession = 0
    storeU.save(p)
  end
  expectRejected(storeU, function()
    return suppliesModule.new(storeU, nil, clock)
  end, "存档 transactionSession 非正整数拒绝而不是猜")
  do
    local p = storeU.load()
    p.transactionSession = 3
    storeU.save(p)
  end
  local suppliesU = suppliesModule.new(storeU, nil, clock)
  local rspU = suppliesU.handlers.ActorSignInReq({}, {sequence = 1})
  assertEqual(rspU.signStat, 10001, "合法 transactionSession 正常结算")
  local okClock = pcall(function() return suppliesModule.new(storeU, 1, "not-a-function") end)
  assertEqual(okClock, false, "非函数 clock 拒绝")
end

print("OFFLINE_SUPPLIES_LUA_OK")
