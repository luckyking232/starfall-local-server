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

-- OfflineTime 最小 stub：与真实模块同接口同语义（UTC+8 05:00 日界），
-- 真实模块由另一任务实现，末尾再用真实模块做集成冒烟。
local DAY_SECONDS = 86400
local RESET_SHIFT = 8 * 3600 - 5 * 3600
package.preload["OfflineTime"] = function()
  local M = {}
  function M.next_daily_reset(timestamp)
    assert(type(timestamp) == "number", "时间戳必须是数值")
    return (math.floor((timestamp + RESET_SHIFT) / DAY_SECONDS) + 1) * DAY_SECONDS - RESET_SHIFT
  end
  function M.day_key(timestamp)
    assert(type(timestamp) == "number", "时间戳必须是数值")
    local boundary = math.floor((timestamp + RESET_SHIFT) / DAY_SECONDS) * DAY_SECONDS - RESET_SHIFT
    return os.date("!%Y-%m-%d", boundary + 8 * 3600)
  end
  return M
end

local DAILY_POINT = 21000015
local TOTAL_POINT = 21000012
local ROLE_EXP = 21000005
local GUILD_EXP = 21000016
local DIAMOND = 21000001
local COIN = 21000003
local ENERGY = 21000004
local CARD_EXP_ITEM = 21010001
local SHARD = 21000301

local SLOT_REWARD = {"1:21000015:20", "1:21000005:80", "1:21000012:20", "1:21000016:20"}

-- 最小合成配置：字段与真实 BaseTaskCommon/BaseTaskPool/BaseTaskTarget/BaseTask/BaseFixed 一致
local baseTaskCommon = {
  [70053201] = {id = 70053201, index = 1, reward = clone(SLOT_REWARD), pool_id = 70053301,
    open_condition = {"70020100:8"}, initial_task = 70053010},
  [70053202] = {id = 70053202, index = 2, reward = clone(SLOT_REWARD), pool_id = 70053301,
    open_condition = {"70020100:8"}, initial_task = 70053002},
  [70053203] = {id = 70053203, index = 3, reward = clone(SLOT_REWARD), pool_id = 70053301,
    open_condition = {"70020100:8"}, initial_task = 70053005},
  [70053204] = {id = 70053204, index = 4, reward = clone(SLOT_REWARD), pool_id = 70053301,
    open_condition = {"70020100:8"}, initial_task = 70053009},
  [70053205] = {id = 70053205, index = 5, reward = clone(SLOT_REWARD), pool_id = 70053301,
    open_condition = {"70020100:8"}, initial_task = 70053101},
}

-- 与真实 BaseTaskPool 70053301 完全一致（16 条，等权 10）
local baseTaskPool = {
  [70053301] = {id = 70053301,
    drop = "3:70053001:1:10|3:70053002:1:10|3:70053003:1:10|3:70053004:1:10|3:70053005:1:10|3:70053006:1:10|3:70053007:1:10|3:70053008:1:10|3:70053009:1:10|3:70053010:1:10|3:70053101:1:10|3:70053102:1:10|3:70053103:1:10|3:70053104:1:10|3:70053106:1:10|3:70053107:1:10"},
}

local baseTaskTarget = {
  [70071001] = {id = 70071001, type = 3, index = 1,
    reward = {"1:21000005:20", "1:21000001:20", "1:21000003:1000"}, unlock_points = 20},
  [70071002] = {id = 70071002, type = 3, index = 2,
    reward = {"1:21000005:20", "1:21000001:20", "1:21010001:1000"}, unlock_points = 40},
  [70071003] = {id = 70071003, type = 3, index = 3,
    reward = {"1:21000005:20", "1:21000001:20", "1:21000003:1000"}, unlock_points = 60},
  [70071011] = {id = 70071011, type = 4, index = 11,
    reward = {"1:21000001:100"}, unlock_points = 20},
  [70071101] = {id = 70071101, type = 2, index = 1, reward = {"1:21000001:200"},
    unlock_points = 10, phase = 1},
  [70071102] = {id = 70071102, type = 2, index = 2, reward = {"1:21000001:200"},
    unlock_points = 20, phase = 1},
  [70071201] = {id = 70071201, type = 2, index = 1, reward = {"1:21000003:10000"},
    unlock_points = 50, phase = 2},
}

-- 只保留模块需要的字段；task_condition/task_parameter/open_condition 与真实 BaseTask 一致
local baseTask = {
  [70053001] = {id = 70053001, task_condition = 400, task_parameter = {50, 21000004},
    open_condition = {"70020100:8"}},
  [70053002] = {id = 70053002, task_condition = 400, task_parameter = {20000, 21000003},
    open_condition = {"70020100:8"}},
  [70053003] = {id = 70053003, task_condition = 451, task_parameter = {20000},
    open_condition = {"70020100:8"}},
  [70053004] = {id = 70053004, task_condition = 201, task_parameter = {30},
    open_condition = {"70020100:8"}},
  [70053005] = {id = 70053005, task_condition = 202, task_parameter = {1},
    open_condition = {"70020100:8"}},
  [70053006] = {id = 70053006, task_condition = 207, task_parameter = {1},
    open_condition = {"70020100:8"}},
  [70053007] = {id = 70053007, task_condition = 204, task_parameter = {1},
    open_condition = {"70020100:8"}},
  [70053008] = {id = 70053008, task_condition = 505, task_parameter = {1},
    open_condition = {"70020100:8"}},
  [70053009] = {id = 70053009, task_condition = 300, task_parameter = {1},
    open_condition = {"70020100:8"}},
  [70053010] = {id = 70053010, task_condition = 500, task_parameter = {1},
    open_condition = {"70020100:8"}},
  [70053101] = {id = 70053101, task_condition = 600, task_parameter = {1, 1003},
    open_condition = {"70020100:8"}},
  [70053102] = {id = 70053102, task_condition = 600, task_parameter = {1, 1001, 3001, 5001},
    open_condition = {"70020100:8"}},
  [70053103] = {id = 70053103, task_condition = 252, task_parameter = {1},
    open_condition = {"70020100:23"}},
  [70053104] = {id = 70053104, task_condition = 602, task_parameter = {1},
    open_condition = {"70020100:20"}},
  [70053106] = {id = 70053106, task_condition = 601, task_parameter = {10, 21000001},
    open_condition = {"70020100:8"}},
  [70053107] = {id = 70053107, task_condition = 400, task_parameter = {10, 21000301},
    open_condition = {"70020100:8"}},
}

local baseFixed = {
  [70010016] = {id = 70010016, array_value = "1|1|1|1|1"},
  [70010017] = {id = 70010017, array_value = "21000015|21000012"},
}

local baseItem = {
  [DIAMOND] = {id = DIAMOND, type = 1},
  [COIN] = {id = COIN, type = 3},
  [ENERGY] = {id = ENERGY, type = 4},
  [ROLE_EXP] = {id = ROLE_EXP, type = 5},
  [GUILD_EXP] = {id = GUILD_EXP, type = 10},
  [TOTAL_POINT] = {id = TOTAL_POINT, type = 102},
  [DAILY_POINT] = {id = DAILY_POINT, type = 102},
  [SHARD] = {id = SHARD, type = 102},
  [CARD_EXP_ITEM] = {id = CARD_EXP_ITEM, type = 101},
}

local basePlayerLevelUp = {
  [21] = {id = 21, next_exp = 150},
  [22] = {id = 22, next_exp = 100},
  [23] = {id = 23, next_exp = 100},
}

local configTables = {
  BaseTaskCommon = baseTaskCommon,
  BaseTaskPool = baseTaskPool,
  BaseTaskTarget = baseTaskTarget,
  BaseTask = baseTask,
  BaseFixed = baseFixed,
  BaseItem = baseItem,
  BasePlayerLevelUp = basePlayerLevelUp,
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
local tasksModule = require("OfflineTasks")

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

-- 2024-01-01 05:00:00 UTC+8（日界整点）
local START = 1704056400
local DAY2 = START + 86400
local now = START
local function clock() return now end
local function setClock(value) now = value end

local function defaultItems()
  return {
    {itemUid = 5001, uin = 10001, itemId = COIN, count = 100000, expireStamp = 0},
    {itemUid = 5002, uin = 10001, itemId = DIAMOND, count = 10, expireStamp = 0},
  }
end

-- 模拟归档播种的 commonTask（结构与真实 GetCommonTaskInfoRsp 解码一致）
local function seededCommonTask(overrides)
  overrides = overrides or {}
  local stamp = overrides.refreshStamp or (START + 60)
  local taskList = {}
  local initial = {70053010, 70053002, 70053005, 70053009, 70053101}
  for index = 1, 5 do
    local task = {uin = 10001, uid = 80000000 + index, taskId = initial[index],
      value = 0, startStamp = stamp, state = 0}
    local patch = overrides.tasks and overrides.tasks[index]
    if patch then
      for key, value in pairs(patch) do task[key] = value end
    end
    table.insert(taskList, {index = index, task = task})
  end
  return {
    taskList = taskList,
    dailyRewards = overrides.dailyRewards or {},
    totalRewards = overrides.totalRewards or {},
    refreshStamp = stamp,
  }
end

local function newHarness(slot, options)
  options = options or {}
  setClock(options.now or START)
  local store = profileModule.new_store(slot)
  store.save({
    actor = {uin = 10001, name = "单机玩家", level = options.level or 21, exp = options.exp or 0},
    items = options.items or defaultItems(),
    cardList = {},
    badges = {},
    teams = {},
    sceneInfos = {},
    commonTask = options.commonTask,
    transactionSession = options.transactionSession,
  })
  return store, tasksModule.new(store, options.session, clock)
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

local function itemCountById(profile, itemId)
  local total = 0
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then total = total + (item.count or 0) end
  end
  return total
end

local function findSlot(profile, index)
  for _, entry in ipairs((profile.commonTask or {}).taskList or {}) do
    if entry.index == index then return entry.task end
  end
  return nil
end

local function goodsMap(goods)
  local map = {}
  for _, drop in ipairs(goods or {}) do
    assertEqual(type(drop), "table", "goods 元素必须是 DropTuple 表")
    assertEqual(drop.item and drop.item.tupleType, 1, "DropTuple.item.tupleType=ITEM")
    assertEqual(type(drop.changeItem), "table", "DropTuple.changeItem 必须是表（客户端 #v.changeItem）")
    assertEqual(#drop.changeItem, 0, "DropTuple.changeItem 为空")
    assertEqual(drop.isNew, false, "DropTuple.isNew=false")
    local allowed = {item = true, changeItem = true, isNew = true}
    for key in pairs(drop) do
      assertTrue(allowed[key], "DropTuple 出现协议外字段：" .. tostring(key))
    end
    local allowedItem = {tupleType = true, itemId = true, count = true, uid = true}
    for key in pairs(drop.item) do
      assertTrue(allowedItem[key], "ItemTuple 出现协议外字段：" .. tostring(key))
    end
    map[drop.item.itemId] = (map[drop.item.itemId] or 0) + drop.item.count
  end
  return map
end

local function assertNoPointGoods(goods, message)
  local map = goodsMap(goods)
  assertEqual(map[DAILY_POINT], nil, message .. "：日活跃点不进弹窗 goods")
  assertEqual(map[TOTAL_POINT], nil, message .. "：总活跃点不进弹窗 goods")
  assertEqual(map[GUILD_EXP], nil, message .. "：公会经验不进弹窗 goods")
  return map
end

-- ============ 模块形状与构造校验 ============
assertEqual(type(tasksModule.new), "function", "OfflineTasks.new 存在")
do
  local _, probe = newHarness("tasks-probe")
  local names = {}
  for name in pairs(probe.handlers) do table.insert(names, name) end
  table.sort(names)
  assertEqual(serialize(names), serialize({"CommonTaskReplaceReq", "CommonTaskRewardReq"}),
    "handlers 恰好两个日常任务写请求（GetCommonTaskInfoReq 仍由 Bootstrap 快照服务）")
  assertEqual(type(probe.sync_time), "function", "sync_time 存在")
  assertEqual(type(probe.record_event), "function", "record_event 存在")
end
do
  local ok = pcall(function() return tasksModule.new(nil) end)
  assertEqual(ok, false, "缺 store 拒绝")
  local okClock = pcall(function()
    local store = profileModule.new_store("tasks-badclock")
    store.save({actor = {uin = 10001}, items = {}, cardList = {}, badges = {}, teams = {}, sceneInfos = {}})
    return tasksModule.new(store, nil, 5)
  end)
  assertEqual(okClock, false, "非函数 clock 拒绝")
  local storeS = profileModule.new_store("tasks-badsession")
  storeS.save({actor = {uin = 10001}, items = {}, cardList = {}, badges = {}, teams = {}, sceneInfos = {}})
  for _, bad in ipairs({0, -2, 1.5, "2", true}) do
    local okBad = pcall(function() return tasksModule.new(storeS, bad, clock) end)
    assertEqual(okBad, false, "非法 session " .. tostring(bad) .. " 拒绝")
  end
end

-- ============ 场景 A：新档初始化（等级达标分配 5 条 initial_task） ============
do
  local storeA, tasksA = newHarness("tasks-a")
  local info = tasksA.sync_time()
  assertEqual(#info.taskList, 5, "初始化 5 条任务")
  local initial = {70053010, 70053002, 70053005, 70053009, 70053101}
  for index = 1, 5 do
    local entry = info.taskList[index]
    assertEqual(entry.index, index, "槽位 index " .. index)
    assertEqual(entry.task.taskId, initial[index], "槽位 " .. index .. " 为 BaseTaskCommon.initial_task")
    assertEqual(entry.task.value or 0, 0, "初始进度 0")
    assertEqual(entry.task.state or 0, 0, "初始状态 NORMAL")
    assertEqual(entry.task.startStamp, START, "初始 startStamp=now")
    assertEqual(entry.task.uin, 10001, "TaskInfo.uin=actor.uin")
    assertTrue(type(entry.task.uid) == "number", "TaskInfo.uid 已分配")
  end
  assertEqual(info.refreshStamp, START, "初始化 refreshStamp=now")
  assertEqual(#info.dailyRewards, 0, "dailyRewards 空")
  assertEqual(#info.totalRewards, 0, "totalRewards 空")
  local profile = storeA.load()
  assertEqual(profile.commonTaskDirty, true, "初始化置 commonTaskDirty")
  local state = profile.commonTaskState
  assertEqual(type(state), "table", "commonTaskState 已建立")
  assertEqual(state.dayKey, "2024-01-01", "dayKey 记录当天")
  assertTrue(type(state.taskSeed) == "number", "taskSeed 已保存")
  assertTrue(type(state.nextTaskUid) == "number", "nextTaskUid 已保存")
  local uids = {}
  for _, entry in ipairs(info.taskList) do
    assertTrue(not uids[entry.task.uid], "uid 不重复")
    uids[entry.task.uid] = true
  end
  local revisionBefore = storeA.revision()
  tasksA.sync_time()
  assertEqual(storeA.revision(), revisionBefore, "同日重复 sync_time 不再写盘")
end

-- 等级不足开放条件（70020100:8）不分配任务，写操作拒绝
do
  local storeA2, tasksA2 = newHarness("tasks-a2", {level = 5})
  local info = tasksA2.sync_time()
  assertEqual(#info.taskList, 0, "等级不足不分配日常任务")
  expectRejected(storeA2, function()
    tasksA2.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  end, "功能未开放领奖拒绝")
  expectRejected(storeA2, function()
    tasksA2.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = info.refreshStamp}, {sequence = 2})
  end, "功能未开放替换拒绝")
end

-- ============ 场景 B：事件推进（可确证条件：400 消耗物品 / 500 登录） ============
do
  local storeB, tasksB = newHarness("tasks-b")
  tasksB.sync_time()
  local result = tasksB.record_event(500, nil, 1)
  assertEqual(result.supported, true, "登录事件受支持")
  assertEqual(serialize(result.finished), serialize({70053010}), "登录任务完成")
  local task1 = findSlot(storeB.load(), 1)
  assertEqual(task1.value, 1, "登录任务进度 1")
  assertEqual(task1.state, 1, "登录任务 FINISHED")
  local again = tasksB.record_event(500, nil, 1)
  assertEqual(#again.advanced, 0, "已完成任务不再推进")
  assertEqual(findSlot(storeB.load(), 1).value, 1, "已完成任务进度不膨胀")

  local r1 = tasksB.record_event(400, COIN, 8000)
  assertEqual(r1.supported, true, "消耗物品事件受支持")
  assertEqual(serialize(r1.advanced), serialize({70053002}), "消耗金币推进槽 2")
  assertEqual(findSlot(storeB.load(), 2).value, 8000, "消耗进度累计")
  assertEqual(findSlot(storeB.load(), 2).state, 0, "未达目标仍 NORMAL")
  tasksB.record_event(400, COIN, 8000)
  local r3 = tasksB.record_event(400, COIN, 8000)
  assertEqual(serialize(r3.finished), serialize({70053002}), "第三次消耗达标完成")
  assertEqual(findSlot(storeB.load(), 2).value, 20000, "进度封顶 task_parameter[1]")
  assertEqual(findSlot(storeB.load(), 2).state, 1, "消耗任务 FINISHED")

  local other = tasksB.record_event(400, ENERGY, 50)
  assertEqual(other.supported, true, "未指派物品的同条件事件仍受支持")
  assertEqual(#other.advanced, 0, "物品不匹配不推进")
  local unsupported = tasksB.record_event(451, nil, 20000)
  assertEqual(unsupported.supported, false, "451（物资补给获得）未接入明确 unsupported")
  assertEqual(#unsupported.advanced, 0, "unsupported 不伪造进度")
  local unsupported2 = tasksB.record_event(202, nil, 1)
  assertEqual(unsupported2.supported, false, "202（挑战物资补给）未接入明确 unsupported")
  assertEqual(findSlot(storeB.load(), 3).value or 0, 0, "槽 3（202）进度不被伪造")
  assertEqual(findSlot(storeB.load(), 3).state or 0, 0, "槽 3 状态不变")
  assertEqual(storeB.load().commonTaskDirty, true, "事件推进置 commonTaskDirty")

  expectRejected(storeB, function() tasksB.record_event(400, nil, 5) end, "消耗事件缺 itemId 拒绝")
  expectRejected(storeB, function() tasksB.record_event(400, COIN, 0) end, "count=0 拒绝")
  expectRejected(storeB, function() tasksB.record_event(400, COIN, -3) end, "count 负数拒绝")
  expectRejected(storeB, function() tasksB.record_event(400, COIN, 1.5) end, "count 非整数拒绝")
  expectRejected(storeB, function() tasksB.record_event("400", COIN, 5) end, "字符串 condition 拒绝")
  expectRejected(storeB, function() tasksB.record_event(400, "21000003", 5) end, "字符串 itemId 拒绝")
  expectRejected(storeB, function() tasksB.record_event(nil, nil, 1) end, "空 condition 拒绝")
end

-- ============ 场景 C：槽位领奖（rewardType=0）真实配置入账 ============
do
  local storeC, tasksC = newHarness("tasks-c")
  tasksC.sync_time()
  tasksC.record_event(500, nil, 1)
  local rsp = tasksC.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  do
    local map = assertNoPointGoods(rsp.goods, "槽位领奖")
    assertEqual(map[ROLE_EXP], 80, "弹窗含玩家经验 80")
    assertEqual(map[DIAMOND], nil, "槽位奖励无钻石")
    assertEqual(#rsp.goods, 1, "仅玩家经验一条展示")
    assertEqual(rsp.goods[1].item.uid, 0, "玩家经验无背包堆 uid=0")
    assertEqual(#rsp.dailyRewards, 0, "dailyRewards 不变")
    assertEqual(#rsp.totalRewards, 0, "totalRewards 不变")
    assertEqual(#rsp.taskList, 5, "回执带完整 taskList")
    assertEqual(findSlot({commonTask = {taskList = rsp.taskList}}, 1).state, 2, "回执任务状态 REWARD")
    assertEqual(rsp.refreshStamp, START, "refreshStamp 不变")
    local allowed = {goods = true, dailyRewards = true, totalRewards = true, taskList = true, refreshStamp = true}
    for key in pairs(rsp) do
      assertTrue(allowed[key], "CommonTaskRewardRsp 协议外字段：" .. tostring(key))
    end
  end
  do
    local profile = storeC.load()
    assertEqual(findSlot(profile, 1).state, 2, "落盘任务状态 REWARD")
    assertEqual(itemCountById(profile, DAILY_POINT), 20, "日活跃点入账 20")
    assertEqual(itemCountById(profile, TOTAL_POINT), 20, "总活跃点入账 20")
    assertEqual(itemCountById(profile, GUILD_EXP), 0, "公会经验不入背包（离线无公会）")
    assertEqual(itemCountById(profile, ROLE_EXP), 0, "玩家经验不入背包")
    assertEqual(profile.actor.exp, 80, "玩家经验入账号 exp")
    assertEqual(profile.actor.level, 21, "80<150 不升级")
    assertEqual(profile.commonTaskDirty, true, "commonTaskDirty 置位")
    assertEqual(profile.itemsDirty, true, "itemsDirty 置位")
  end
  expectRejected(storeC, function()
    tasksC.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 2})
  end, "重复领奖拒绝（已领取不可重置）")
  expectRejected(storeC, function()
    tasksC.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 2}, {sequence = 3})
  end, "未完成任务领奖拒绝")
  expectRejected(storeC, function()
    tasksC.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 9}, {sequence = 4})
  end, "未知槽位拒绝")
  -- 经验升级：完成并领取槽 2（累计 160 经验，21 级需 150 → 升 22 级余 10）
  tasksC.record_event(400, COIN, 20000)
  local rsp2c = tasksC.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 2}, {sequence = 5})
  do
    assertEqual(rsp2c.goods[1].item.itemId, ROLE_EXP, "槽 2 领奖弹窗玩家经验")
    local profile = storeC.load()
    assertEqual(profile.actor.level, 22, "累计 160 经验升 22 级（21 级需 150）")
    assertEqual(profile.actor.exp, 10, "升级后余 10 经验")
    assertEqual(itemCountById(profile, DAILY_POINT), 40, "两个槽位日活跃点 40")
    assertEqual(itemCountById(profile, TOTAL_POINT), 40, "两个槽位总活跃点 40")
  end
end

-- ============ 场景 D：日目标（rewardType=3）单领与一键全领 ============
do
  local storeD, tasksD = newHarness("tasks-d")
  tasksD.sync_time()
  tasksD.record_event(500, nil, 1)
  tasksD.record_event(400, COIN, 20000)
  tasksD.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  tasksD.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 2}, {sequence = 2})
  -- 日活跃点 40：70071001（20）与 70071002（40）达标
  expectRejected(storeD, function()
    tasksD.handlers.CommonTaskRewardReq({rewardType = 3, rewardId = 70071003}, {sequence = 3})
  end, "日目标未达档拒绝（40<60）")
  expectRejected(storeD, function()
    tasksD.handlers.CommonTaskRewardReq({rewardType = 3, rewardId = 70071011}, {sequence = 4})
  end, "type=4 目标不能按日目标领取")
  expectRejected(storeD, function()
    tasksD.handlers.CommonTaskRewardReq({rewardType = 3, rewardId = 99999999}, {sequence = 5})
  end, "未知日目标拒绝")
  local before = storeD.load()
  local coinBefore = itemCountById(before, COIN)
  local diamondBefore = itemCountById(before, DIAMOND)
  local rsp = tasksD.handlers.CommonTaskRewardReq({rewardType = 3, rewardId = 0}, {sequence = 6})
  do
    local map = assertNoPointGoods(rsp.goods, "日目标一键领取")
    assertEqual(map[ROLE_EXP], 40, "两档玩家经验合并 40")
    assertEqual(map[DIAMOND], 40, "两档钻石合并 40")
    assertEqual(map[COIN], 1000, "第一档金币 1000")
    assertEqual(map[CARD_EXP_ITEM], 1000, "第二档经验道具 1000")
    assertEqual(serialize(rsp.dailyRewards), serialize({70071001, 70071002}), "dailyRewards 按 index 顺序记录")
    assertEqual(#rsp.totalRewards, 0, "totalRewards 不变")
    assertEqual(#rsp.taskList, 5, "回执带完整 taskList")
    local profile = storeD.load()
    assertEqual(serialize(profile.commonTask.dailyRewards), serialize({70071001, 70071002}), "落盘 dailyRewards")
    assertEqual(itemCountById(profile, COIN), coinBefore + 1000, "金币入账")
    assertEqual(itemCountById(profile, DIAMOND), diamondBefore + 40, "钻石入账")
    assertEqual(itemCountById(profile, CARD_EXP_ITEM), 1000, "经验道具入账")
    assertEqual(itemCountById(profile, DAILY_POINT), 40, "领取不消耗日活跃点")
    assertEqual(profile.actor.exp, 160 + 40 - 150, "经验 2*80+40-150 升级后余 50")
    assertEqual(profile.actor.level, 22, "两档经验触发升级")
  end
  expectRejected(storeD, function()
    tasksD.handlers.CommonTaskRewardReq({rewardType = 3, rewardId = 0}, {sequence = 7})
  end, "一键领取后无可领档位拒绝")
  expectRejected(storeD, function()
    tasksD.handlers.CommonTaskRewardReq({rewardType = 3, rewardId = 70071001}, {sequence = 8})
  end, "日目标重复领取拒绝")
  -- 按 id 单领日目标
  local storeD2, tasksD2 = newHarness("tasks-d2")
  tasksD2.sync_time()
  tasksD2.record_event(500, nil, 1)
  tasksD2.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  local single = tasksD2.handlers.CommonTaskRewardReq({rewardType = 3, rewardId = 70071001}, {sequence = 2})
  assertEqual(serialize(single.dailyRewards), serialize({70071001}), "按 id 单领日目标")
  expectRejected(storeD2, function()
    tasksD2.handlers.CommonTaskRewardReq({rewardType = 3, rewardId = 70071002}, {sequence = 3})
  end, "单领未达档拒绝（20<40）")
end

-- ============ 场景 E：总目标（rewardType=2）与 phase 门槛 ============
do
  local storeE, tasksE = newHarness("tasks-e")
  tasksE.sync_time()
  tasksE.record_event(500, nil, 1)
  tasksE.record_event(400, COIN, 20000)
  tasksE.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  tasksE.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 2}, {sequence = 2})
  -- 总活跃点 40
  expectRejected(storeE, function()
    tasksE.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 70071201}, {sequence = 3})
  end, "phase2 在 phase1 未完成时锁定拒绝")
  expectRejected(storeE, function()
    tasksE.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 0}, {sequence = 4})
  end, "总目标无一键领取（原客户端只发指定 id）拒绝")
  expectRejected(storeE, function()
    tasksE.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 70071001}, {sequence = 5})
  end, "日目标不能按总目标领取")
  local rsp1 = tasksE.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 70071101}, {sequence = 6})
  do
    local map = assertNoPointGoods(rsp1.goods, "总目标领取")
    assertEqual(map[DIAMOND], 200, "70071101 奖励钻石 200")
    assertEqual(serialize(rsp1.totalRewards), serialize({70071101}), "totalRewards 记录")
    assertEqual(serialize(rsp1.dailyRewards), serialize({}), "dailyRewards 不变")
    local profile = storeE.load()
    assertEqual(serialize(profile.commonTask.totalRewards), serialize({70071101}), "落盘 totalRewards")
    assertEqual(itemCountById(profile, TOTAL_POINT), 40, "领取不消耗总活跃点")
  end
  expectRejected(storeE, function()
    tasksE.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 70071101}, {sequence = 7})
  end, "总目标重复领取拒绝")
  expectRejected(storeE, function()
    tasksE.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 70071201}, {sequence = 8})
  end, "phase1 未齐仍锁定")
  tasksE.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 70071102}, {sequence = 9})
  expectRejected(storeE, function()
    tasksE.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 70071201}, {sequence = 10})
  end, "phase 解锁但点数不足拒绝（40<50）")
  -- 播种 60 总点且 phase1 已齐的档验证 phase2 可领
  local storeE3, tasksE3 = newHarness("tasks-e3", {
    commonTask = seededCommonTask({
      tasks = {[1] = {state = 2, value = 1}, [2] = {state = 2, value = 20000}},
      totalRewards = {70071101, 70071102},
    }),
    items = {
      {itemUid = 5001, uin = 10001, itemId = COIN, count = 100000, expireStamp = 0},
      {itemUid = 5003, uin = 10001, itemId = TOTAL_POINT, count = 60, expireStamp = 0},
      {itemUid = 5004, uin = 10001, itemId = DAILY_POINT, count = 60, expireStamp = 0},
    },
  })
  local rsp3 = tasksE3.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 70071201}, {sequence = 1})
  do
    local map = assertNoPointGoods(rsp3.goods, "phase2 领取")
    assertEqual(map[COIN], 10000, "70071201 奖励金币 10000")
    local profile = storeE3.load()
    assertEqual(serialize(profile.commonTask.totalRewards), serialize({70071101, 70071102, 70071201}),
      "totalRewards 追加 phase2")
  end
end

-- ============ 场景 F：替换（真实池权重、排除、限额、refreshStamp/startStamp） ============
local POOL_IDS = {70053001, 70053002, 70053003, 70053004, 70053005, 70053006, 70053007, 70053008,
  70053009, 70053010, 70053101, 70053102, 70053103, 70053104, 70053106, 70053107}
local function poolSet()
  local set = {}
  for _, id in ipairs(POOL_IDS) do set[id] = true end
  return set
end
do
  local storeF, tasksF = newHarness("tasks-f")
  tasksF.sync_time()
  local before = storeF.load()
  local oldStamp = before.commonTask.refreshStamp
  setClock(START + 120)
  local rsp = tasksF.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = oldStamp}, {sequence = 1})
  do
    assertEqual(#rsp.taskList, 5, "替换回执完整 taskList")
    assertEqual(rsp.refreshStamp, START + 120, "替换后 refreshStamp=now")
    local assigned = {}
    for _, entry in ipairs(rsp.taskList) do assigned[entry.task.taskId] = entry.index end
    local newTask = findSlot({commonTask = {taskList = rsp.taskList}}, 1)
    assertTrue(poolSet()[newTask.taskId], "新任务来自真实池")
    assertTrue(newTask.taskId ~= 70053010, "新任务不是原任务")
    assertTrue(newTask.taskId ~= 70053103, "等级不足 23 的 70053103 被排除")
    for _, entry in ipairs(rsp.taskList) do
      if entry.index ~= 1 then
        assertTrue(assigned[newTask.taskId] ~= entry.index, "新任务不与其他槽重复")
      end
    end
    assertEqual(newTask.value or 0, 0, "新任务进度 0")
    assertEqual(newTask.state or 0, 0, "新任务 NORMAL")
    assertEqual(newTask.startStamp, START + 120, "新任务 startStamp=新 refreshStamp（客户端据此识别替换）")
    local oldUid = findSlot(before, 1).uid
    assertTrue(newTask.uid > oldUid, "新任务 uid 递增")
    for _, entry in ipairs(rsp.taskList) do
      if entry.index ~= 1 then
        assertEqual(entry.task.startStamp, oldStamp, "其他槽 startStamp 不变")
      end
    end
    local profile = storeF.load()
    local state = profile.commonTaskState
    assertEqual(state.replaceCounts[1], 1, "替换计数 +1")
    assertEqual(state.drawCount, 1, "抽选计数 +1")
    assertEqual(#state.drawLog, 1, "抽选记录已保存")
    assertEqual(state.drawLog[1].slot, 1, "抽选记录槽位")
    assertEqual(state.drawLog[1].taskId, newTask.taskId, "抽选记录任务")
    assertEqual(profile.commonTaskDirty, true, "替换置 commonTaskDirty")
  end
  expectRejected(storeF, function()
    tasksF.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = START + 120}, {sequence = 2})
  end, "同槽当日替换次数耗尽拒绝（BaseFixed 70010016=1）")
  local rsp2 = tasksF.handlers.CommonTaskReplaceReq({index = 2, refreshStamp = START + 120}, {sequence = 3})
  assertEqual(rsp2.refreshStamp, START + 120, "其他槽仍可替换")
  expectRejected(storeF, function()
    tasksF.handlers.CommonTaskReplaceReq({index = 3, refreshStamp = START}, {sequence = 4})
  end, "过期 refreshStamp 拒绝")
  expectRejected(storeF, function()
    tasksF.handlers.CommonTaskReplaceReq({index = 9, refreshStamp = START + 120}, {sequence = 5})
  end, "未知槽位替换拒绝")
end

-- 已完成/已领取任务不可替换（独立档，避免替换结果不确定）
do
  local storeF1b, tasksF1b = newHarness("tasks-f1b")
  tasksF1b.sync_time()
  tasksF1b.record_event(500, nil, 1)
  expectRejected(storeF1b, function()
    tasksF1b.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = START}, {sequence = 1})
  end, "已完成任务替换拒绝")
  tasksF1b.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 2})
  expectRejected(storeF1b, function()
    tasksF1b.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = START}, {sequence = 3})
  end, "已领取任务替换拒绝")
end

-- 替换可复现：相同存档状态（同 uin）两个独立 harness 抽中同一任务
do
  local _, tasksF1 = newHarness("tasks-f2a")
  local _, tasksF2 = newHarness("tasks-f2b")
  tasksF1.sync_time()
  tasksF2.sync_time()
  local r1 = tasksF1.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = START}, {sequence = 1})
  local r2 = tasksF2.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = START}, {sequence = 1})
  assertEqual(findSlot({commonTask = {taskList = r1.taskList}}, 1).taskId,
    findSlot({commonTask = {taskList = r2.taskList}}, 1).taskId, "同种子同槽替换结果可复现")
  local r1b = tasksF1.handlers.CommonTaskReplaceReq({index = 2, refreshStamp = START}, {sequence = 2})
  local r1c = tasksF1.handlers.CommonTaskReplaceReq({index = 3, refreshStamp = START}, {sequence = 3})
  local r2b = tasksF2.handlers.CommonTaskReplaceReq({index = 2, refreshStamp = START}, {sequence = 2})
  local r2c = tasksF2.handlers.CommonTaskReplaceReq({index = 3, refreshStamp = START}, {sequence = 3})
  assertEqual(findSlot({commonTask = {taskList = r1b.taskList}}, 2).taskId,
    findSlot({commonTask = {taskList = r2b.taskList}}, 2).taskId, "第二次抽选可复现")
  assertEqual(findSlot({commonTask = {taskList = r1c.taskList}}, 3).taskId,
    findSlot({commonTask = {taskList = r2c.taskList}}, 3).taskId, "第三次抽选可复现")
  local distinct = {}
  distinct[findSlot({commonTask = {taskList = r1.taskList}}, 1).taskId] = true
  distinct[findSlot({commonTask = {taskList = r1b.taskList}}, 2).taskId] = true
  distinct[findSlot({commonTask = {taskList = r1c.taskList}}, 3).taskId] = true
  local count = 0
  for _ in pairs(distinct) do count = count + 1 end
  assertTrue(count >= 2, "抽选不是固定同一任务（3 抽至少 2 种结果）")
end

-- 跨天替换限额重置 + 连续抽选不重复占用其他槽
do
  local storeF3, tasksF3 = newHarness("tasks-f3")
  tasksF3.sync_time()
  local drawn = {}
  for day = 0, 3 do
    setClock(START + day * 86400 + 120)
    tasksF3.sync_time() -- 先结算跨天重置，再读取当前 refreshStamp
    local current = findSlot(storeF3.load(), 1)
    local others = {}
    for _, entry in ipairs(storeF3.load().commonTask.taskList) do
      if entry.index ~= 1 then others[entry.task.taskId] = true end
    end
    local stamp = storeF3.load().commonTask.refreshStamp
    local rsp = tasksF3.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = stamp},
      {sequence = 100 + day})
    local newId = findSlot({commonTask = {taskList = rsp.taskList}}, 1).taskId
    assertTrue(newId ~= current.taskId, "第 " .. day .. " 天替换结果不同于原任务")
    assertTrue(not others[newId], "第 " .. day .. " 天替换结果不占用其他槽任务")
    drawn[newId] = (drawn[newId] or 0) + 1
  end
  local distinct = 0
  for _ in pairs(drawn) do distinct = distinct + 1 end
  assertTrue(distinct >= 2, "跨天多次替换出现不同任务（非固定塞同一个）")
end

-- 候选被排除规则掏空时明确报错而不是硬塞
do
  local storeF4, tasksF4 = newHarness("tasks-f4")
  tasksF4.sync_time()
  local originalDrop = baseTaskPool[70053301].drop
  baseTaskPool[70053301].drop =
    "3:70053010:1:10|3:70053002:1:10|3:70053005:1:10|3:70053009:1:10|3:70053101:1:10"
  local ok = pcall(function()
    tasksF4.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = START}, {sequence = 1})
  end)
  baseTaskPool[70053301].drop = originalDrop
  assertEqual(ok, false, "候选全部在排除集内拒绝而不是固定塞任务")
  local retry = tasksF4.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = START}, {sequence = 1})
  assertTrue(poolSet()[findSlot({commonTask = {taskList = retry.taskList}}, 1).taskId],
    "恢复配置后同 sequence 正常结算")
end

-- ============ 场景 G：跨 05:00(+8) 日重置 ============
do
  local storeG, tasksG = newHarness("tasks-g")
  tasksG.sync_time()
  tasksG.record_event(500, nil, 1)
  tasksG.record_event(400, COIN, 20000)
  tasksG.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  tasksG.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 2}, {sequence = 2})
  tasksG.handlers.CommonTaskRewardReq({rewardType = 3, rewardId = 0}, {sequence = 3})
  tasksG.handlers.CommonTaskRewardReq({rewardType = 2, rewardId = 70071101}, {sequence = 4})
  local replacedRsp = tasksG.handlers.CommonTaskReplaceReq({index = 5, refreshStamp = START}, {sequence = 5})
  local replacedId = findSlot({commonTask = {taskList = replacedRsp.taskList}}, 5).taskId
  local day1Stamps = {}
  for _, entry in ipairs(storeG.load().commonTask.taskList) do
    day1Stamps[entry.index] = entry.task.startStamp
  end
  assertEqual(itemCountById(storeG.load(), DAILY_POINT), 40, "日终：日活跃点 40")
  assertEqual(itemCountById(storeG.load(), TOTAL_POINT), 40, "日终：总活跃点 40")

  setClock(DAY2 - 1) -- 04:59:59 +8 仍属当天
  local beforeReset = tasksG.sync_time()
  assertEqual(#beforeReset.dailyRewards, 2, "05:00 前不重置")
  assertEqual(itemCountById(storeG.load(), DAILY_POINT), 40, "05:00 前日活跃点保留")

  setClock(DAY2) -- 05:00:00 +8 进入新一天
  local info = tasksG.sync_time()
  do
    assertEqual(#info.dailyRewards, 0, "日重置清空 dailyRewards")
    assertEqual(serialize(info.totalRewards), serialize({70071101}), "日重置保留 totalRewards（不清账号总进度）")
    for _, entry in ipairs(info.taskList) do
      assertEqual(entry.task.value or 0, 0, "日重置任务进度清零（槽 " .. entry.index .. "）")
      assertEqual(entry.task.state or 0, 0, "日重置任务状态 NORMAL（槽 " .. entry.index .. "）")
    end
    assertEqual(findSlot({commonTask = {taskList = info.taskList}}, 5).taskId, replacedId,
      "日重置保留被替换的任务（不还原 initial_task）")
    assertEqual(info.refreshStamp, DAY2, "日重置 bump refreshStamp")
    for index, stamp in pairs(day1Stamps) do
      local task = findSlot({commonTask = {taskList = info.taskList}}, index)
      assertEqual(task.startStamp, stamp, "日重置不改 startStamp（槽 " .. index .. "）")
    end
    local profile = storeG.load()
    assertEqual(itemCountById(profile, DAILY_POINT), 0, "日重置清零日活跃点物品")
    assertEqual(itemCountById(profile, TOTAL_POINT), 40, "日重置保留总活跃点")
    assertEqual(profile.commonTaskState.dayKey, "2024-01-02", "dayKey 进入新一天")
    assertEqual(profile.commonTaskState.replaceCounts[5], nil, "替换限额按日重置")
    assertEqual(profile.commonTaskDirty, true, "重置置 commonTaskDirty")
  end
  -- 重置后领奖状态可重新走完一天
  local again = tasksG.record_event(500, nil, 1)
  assertEqual(serialize(again.finished), serialize({70053010}), "新一天登录任务重新完成")
  local rsp = tasksG.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 6})
  assertEqual(findSlot({commonTask = {taskList = rsp.taskList}}, 1).state, 2, "新一天可重新领奖")
  assertEqual(itemCountById(storeG.load(), DAILY_POINT), 20, "新一天日活跃点重新累计")
  assertEqual(itemCountById(storeG.load(), TOTAL_POINT), 60, "总活跃点持续累计")
end

-- 日重置由写操作路径触发（无显式 sync_time）且失败操作不回滚重置
do
  local storeG2, tasksG2 = newHarness("tasks-g2")
  tasksG2.sync_time()
  tasksG2.record_event(500, nil, 1)
  tasksG2.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  assertEqual(itemCountById(storeG2.load(), DAILY_POINT), 20, "日终前置：日活跃点 20")
  setClock(DAY2 + 30)
  local ok = pcall(function()
    tasksG2.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 2})
  end)
  assertEqual(ok, false, "跨天后任务已重置，旧完成态领奖拒绝")
  local profile = storeG2.load()
  assertEqual(itemCountById(profile, DAILY_POINT), 0, "写操作路径触发日重置且不被失败回滚")
  assertEqual(findSlot(profile, 1).state or 0, 0, "跨天后任务回到 NORMAL")
  assertEqual(profile.commonTask.refreshStamp, DAY2 + 30, "重置 bump refreshStamp 到当前时间")
  expectRejected(storeG2, function()
    tasksG2.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = START}, {sequence = 3})
  end, "重置后旧 refreshStamp 替换拒绝")
end

-- ============ 场景 H：非法输入 ============
do
  local storeH, tasksH = newHarness("tasks-h")
  tasksH.sync_time()
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq(nil, {sequence = 1})
  end, "空领奖消息拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq({rewardType = 1, rewardId = 1}, {sequence = 2})
  end, "rewardType=1 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq({rewardType = 4, rewardId = 1}, {sequence = 3})
  end, "rewardType=4（探索页，不属于本协议）拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq({rewardType = "0", rewardId = 1}, {sequence = 4})
  end, "字符串 rewardType 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1.5}, {sequence = 5})
  end, "非整数 rewardId 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = -1}, {sequence = 6})
  end, "负 rewardId 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq({rewardId = 1}, {sequence = 7})
  end, "缺 rewardType 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq({rewardType = 0}, {sequence = 8})
  end, "缺 rewardId 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, nil)
  end, "缺 head 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {})
  end, "缺 sequence 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskReplaceReq(nil, {sequence = 9})
  end, "空替换消息拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskReplaceReq({index = 1}, {sequence = 10})
  end, "替换缺 refreshStamp 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskReplaceReq({index = "1", refreshStamp = START}, {sequence = 11})
  end, "字符串 index 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskReplaceReq({index = 1, refreshStamp = "abc"}, {sequence = 12})
  end, "非数值 refreshStamp 拒绝")
  expectRejected(storeH, function()
    tasksH.handlers.CommonTaskReplaceReq({index = 1.5, refreshStamp = START}, {sequence = 13})
  end, "非整数 index 拒绝")
end

-- ============ 场景 I：同 sequence 幂等与会话隔离 ============
do
  local storeI, tasksI = newHarness("tasks-i", {transactionSession = 1, session = 1})
  tasksI.sync_time()
  tasksI.record_event(500, nil, 1)
  local first = tasksI.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 9})
  do
    local revisionBefore = storeI.revision()
    local snapshotBefore = serialize(storeI.load())
    local replay = tasksI.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 9})
    assertEqual(serialize(replay), serialize(first), "同会话同 sequence 返回首次完整回执")
    assertEqual(storeI.revision(), revisionBefore, "重发不推进存档版本")
    assertEqual(serialize(storeI.load()), snapshotBefore, "重发不重复发放")
  end
  do
    local replace = tasksI.handlers.CommonTaskReplaceReq({index = 2, refreshStamp = START}, {sequence = 9})
    assertEqual(#replace.taskList, 5, "跨请求同 sequence 不串键（替换正常结算）")
  end
  -- 新会话同 sequence：合法新操作可执行，已领奖状态不可重置
  local tasksI2 = tasksModule.new(storeI, 2, clock)
  expectRejected(storeI, function()
    tasksI2.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 9})
  end, "新会话同 sequence 重放领奖不重置已领取状态")
  local replace2 = tasksI2.handlers.CommonTaskReplaceReq({index = 3, refreshStamp = START}, {sequence = 9})
  assertEqual(#replace2.taskList, 5, "新会话同 sequence 合法替换可执行")
  local replayOld = tasksI.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 9})
  assertEqual(serialize(replayOld), serialize(first), "旧会话回执按旧键取回")
  assertEqual(itemCountById(storeI.load(), DAILY_POINT), 20, "全程只发放一次槽 1 奖励")
end

-- 未传 session 回落 profile.transactionSession
do
  local storeI2, tasksI2 = newHarness("tasks-i2", {transactionSession = 3})
  tasksI2.sync_time()
  tasksI2.record_event(500, nil, 1)
  local r1 = tasksI2.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  local explicit3 = tasksModule.new(storeI2, 3, clock)
  local replay = explicit3.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  assertEqual(serialize(replay), serialize(r1), "回落会话与显式会话同键")
end

-- ============ 场景 J：重启恢复 ============
do
  local storeJ1, tasksJ1 = newHarness("tasks-j")
  tasksJ1.sync_time()
  tasksJ1.record_event(500, nil, 1)
  local firstJ = tasksJ1.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  local replaceJ = tasksJ1.handlers.CommonTaskReplaceReq({index = 2, refreshStamp = START}, {sequence = 2})
  local replacedSlot2 = findSlot({commonTask = {taskList = replaceJ.taskList}}, 2).taskId

  local storeJ2 = profileModule.new_store("tasks-j")
  local tasksJ2 = tasksModule.new(storeJ2, nil, clock)
  do
    local profile = storeJ2.load()
    assertEqual(findSlot(profile, 1).state, 2, "重启后领奖状态恢复")
    assertEqual(findSlot(profile, 2).taskId, replacedSlot2, "重启后替换结果恢复")
    assertEqual(itemCountById(profile, DAILY_POINT), 20, "重启后活跃点恢复")
    assertEqual(profile.commonTaskState.drawCount, 1, "重启后抽选计数恢复")
  end
  do
    local revisionBefore = storeJ2.revision()
    local replay = tasksJ2.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
    assertEqual(serialize(replay), serialize(firstJ), "重启后同 sequence 返回首次回执")
    assertEqual(storeJ2.revision(), revisionBefore, "重启后重发不推进版本")
    assertEqual(itemCountById(storeJ2.load(), DAILY_POINT), 20, "重启后重发不重复发放")
  end
  -- 重启后抽选序列与不间断孪生档一致
  local storeJ3, tasksJ3 = newHarness("tasks-j3")
  tasksJ3.sync_time()
  tasksJ3.record_event(500, nil, 1)
  tasksJ3.handlers.CommonTaskRewardReq({rewardType = 0, rewardId = 1}, {sequence = 1})
  tasksJ3.handlers.CommonTaskReplaceReq({index = 2, refreshStamp = START}, {sequence = 2})
  local twinNext = tasksJ3.handlers.CommonTaskReplaceReq({index = 3, refreshStamp = START}, {sequence = 3})
  local resumedNext = tasksJ2.handlers.CommonTaskReplaceReq({index = 3, refreshStamp = START}, {sequence = 3})
  assertEqual(findSlot({commonTask = {taskList = resumedNext.taskList}}, 3).taskId,
    findSlot({commonTask = {taskList = twinNext.taskList}}, 3).taskId,
    "重启后抽选序列与不间断档一致（种子与计数持久化）")
end

-- ============ 场景 K：播种档（归档 commonTask）接管与跨天 ============
do
  local storeK, tasksK = newHarness("tasks-k", {
    commonTask = seededCommonTask({
      tasks = {[1] = {value = 1, state = 1}},
      totalRewards = {70071101, 70071102},
    }),
    items = {
      {itemUid = 5001, uin = 10001, itemId = COIN, count = 100000, expireStamp = 0},
      {itemUid = 5003, uin = 10001, itemId = TOTAL_POINT, count = 45, expireStamp = 0},
      {itemUid = 5004, uin = 10001, itemId = DAILY_POINT, count = 10, expireStamp = 0},
    },
  })
  local info = tasksK.sync_time()
  assertEqual(#info.taskList, 5, "播种任务列表保留")
  assertEqual(findSlot({commonTask = {taskList = info.taskList}}, 1).state, 1, "播种完成态保留")
  assertEqual(serialize(info.totalRewards), serialize({70071101, 70071102}), "播种 totalRewards 保留")
  assertEqual(info.refreshStamp, START + 60, "同日不 bump refreshStamp")
  local profile = storeK.load()
  assertEqual(profile.commonTaskState.dayKey, "2024-01-01", "以 refreshStamp 推导 dayKey")
  assertTrue(profile.commonTaskState.nextTaskUid > 80000005, "nextTaskUid 接管既有 uid 最大值")
  assertEqual(itemCountById(profile, DAILY_POINT), 10, "同日不清日活跃点")
  -- 跨天：播种档重置
  setClock(DAY2 + 10)
  local info2 = tasksK.sync_time()
  assertEqual(findSlot({commonTask = {taskList = info2.taskList}}, 1).state or 0, 0, "播种档跨天重置完成态")
  assertEqual(serialize(info2.totalRewards), serialize({70071101, 70071102}), "播种档跨天保留总进度")
  assertEqual(itemCountById(storeK.load(), DAILY_POINT), 0, "播种档跨天清日活跃点")
  assertEqual(itemCountById(storeK.load(), TOTAL_POINT), 45, "播种档跨天保留总活跃点")
  assertEqual(info2.refreshStamp, DAY2 + 10, "播种档跨天 bump refreshStamp")
end

-- ============ 场景 L：真实 OfflineTime 集成冒烟（替换 stub 后重载） ============
do
  package.loaded["OfflineTime"] = nil
  package.preload["OfflineTime"] = nil
  package.loaded["OfflineTasks"] = nil
  local realTasksModule = require("OfflineTasks")
  local realTime = require("OfflineTime")
  assertEqual(realTime.day_key(START), "2024-01-01", "真实 OfflineTime 日界与 stub 一致")
  assertEqual(realTime.day_key(DAY2), "2024-01-02", "真实 OfflineTime 跨天与 stub 一致")
  setClock(START)
  local store = profileModule.new_store("tasks-realtime")
  store.save({
    actor = {uin = 10001, name = "单机玩家", level = 21, exp = 0},
    items = defaultItems(),
    cardList = {}, badges = {}, teams = {}, sceneInfos = {},
  })
  local tasks = realTasksModule.new(store, nil, clock)
  local info = tasks.sync_time()
  assertEqual(#info.taskList, 5, "真实 OfflineTime 下初始化正常")
  tasks.record_event(500, nil, 1)
  setClock(DAY2)
  local info2 = tasks.sync_time()
  assertEqual(findSlot({commonTask = {taskList = info2.taskList}}, 1).state or 0, 0,
    "真实 OfflineTime 跨 05:00 重置生效")
  assertEqual(info2.refreshStamp, DAY2, "真实 OfflineTime 重置 bump refreshStamp")
  -- 恢复 stub 以免影响后续（本文件已结束使用）
end

print("OFFLINE_TASKS_LUA_OK")
