local OfflineTime = require("OfflineTime")

local M = {}

local TUPLE_TYPE_ITEM = 1
local POOL_DROP_TASK = 3
local STATE_NORMAL = 0
local STATE_FINISHED = 1
local STATE_REWARD = 2
local REWARD_TYPE_TASK = 0
local REWARD_TYPE_TOTAL = 2
local REWARD_TYPE_DAILY = 3
local TARGET_TYPE_TOTAL = 2
local TARGET_TYPE_DAILY = 3
local POINTS_ITEM_CONFIG = 70010017
local REPLACE_LIMIT_CONFIG = 70010016
local ITEM_TYPE_ROLE_EXP = 5
local ITEM_TYPE_GUILD_EXP = 10
local CONDITION_LV = 70020100
-- 可确证语义的事件条件（BaseWord_cn：400=累计消耗{item}{n}，500=登录游戏{n}次）；
-- 其余条件（战斗/补给/探索/养成）待对应模块接入后再开放，未接入前明确 unsupported
local CONDITION_CONSUME_ITEM = 400
local CONDITION_LOGIN = 500
local SUPPORTED_CONDITIONS = {
  [CONDITION_CONSUME_ITEM] = true,
  [CONDITION_LOGIN] = true,
}

local SPLITMIX_GAMMA = 0x9E3779B97F4A7C15
local FNV_OFFSET = 0xcbf29ce484222325
local FNV_PRIME = 0x100000001b3
local NON_NEGATIVE_MASK = 0x7FFFFFFFFFFFFFFF

local function clone(value, seen)
  if type(value) ~= "table" then
    return value
  end
  seen = seen or {}
  if seen[value] then
    return seen[value]
  end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do
    result[clone(key, seen)] = clone(item, seen)
  end
  return result
end

local function requireSequence(head)
  local sequence = type(head) == "table" and head.sequence or nil
  if sequence == nil or tostring(sequence) == "" then
    error("任务请求缺少 sequence，无法构造幂等键")
  end
  return tostring(sequence)
end

local function requireSession(store, session)
  if session == nil then
    local profile = store.load()
    session = type(profile) == "table" and profile.transactionSession or nil
    if session == nil then
      session = 1
    end
  end
  if type(session) ~= "number" or session % 1 ~= 0 or session < 1 then
    error("任务会话 session 必须为正整数：" .. tostring(session))
  end
  return session
end

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tableName .. " 配置：" .. tostring(id))
  end
  return config
end

local function requireActor(profile)
  local actor = profile.actor
  if type(actor) ~= "table" then
    error("存档缺少 actor")
  end
  if type(actor.level) ~= "number" or actor.level % 1 ~= 0 or actor.level < 1 then
    error("玩家等级无效：" .. tostring(actor.level))
  end
  return actor
end

-- BaseFixed 70010017 = "日活跃点物品|总活跃点物品"（真实值 21000015|21000012）
local function pointsItemIds()
  local fixed = requireConfig(POINTS_ITEM_CONFIG, "BaseFixed")
  if type(fixed.array_value) ~= "string" then
    error("BaseFixed 缺少 array_value：" .. POINTS_ITEM_CONFIG)
  end
  local daily, total = fixed.array_value:match("^(%d+)|(%d+)$")
  if not daily then
    error("BaseFixed " .. POINTS_ITEM_CONFIG .. " 应为 日活跃点|总活跃点：" .. fixed.array_value)
  end
  return tonumber(daily), tonumber(total)
end

-- BaseFixed 70010016 = 每槽位每日替换次数（"1|1|1|1|1"，位于任务配置段 70010014-70010017）
local function replaceLimit(index)
  local fixed = requireConfig(REPLACE_LIMIT_CONFIG, "BaseFixed")
  if type(fixed.array_value) ~= "string" then
    error("BaseFixed 缺少 array_value：" .. REPLACE_LIMIT_CONFIG)
  end
  local limits = {}
  for token in string.gmatch(fixed.array_value, "[^|]+") do
    local count = tonumber(token)
    if not count or count % 1 ~= 0 or count < 0 then
      error("BaseFixed " .. REPLACE_LIMIT_CONFIG .. " 替换次数无效：" .. fixed.array_value)
    end
    table.insert(limits, count)
  end
  local limit = limits[index]
  if limit == nil then
    error("BaseFixed " .. REPLACE_LIMIT_CONFIG .. " 缺少槽位替换次数：" .. tostring(index))
  end
  return limit
end

local function commonRows()
  if type(TableData) ~= "table" or type(TableData.GetTable) ~= "function" then
    error("缺少 TableData.GetTable")
  end
  local configTable = TableData.GetTable("BaseTaskCommon")
  if type(configTable) ~= "table" then
    error("缺少 BaseTaskCommon 配置表")
  end
  local rows = {}
  for _, row in pairs(configTable) do
    if type(row) == "table" and type(row.index) == "number" then
      table.insert(rows, row)
    end
  end
  table.sort(rows, function(a, b) return a.index < b.index end)
  if #rows == 0 then
    error("BaseTaskCommon 配置为空")
  end
  return rows
end

local function rowForIndex(index)
  for _, row in ipairs(commonRows()) do
    if row.index == index then
      return row
    end
  end
  error("BaseTaskCommon 缺少槽位：" .. tostring(index))
end

-- open_condition 形如 {"70020100:8"}：CONDITION_ENUM.LV，玩家等级 >= 参数
local function conditionsMet(profile, conditions)
  if conditions == nil then
    return true
  end
  if type(conditions) ~= "table" then
    error("开放条件格式无效：" .. tostring(conditions))
  end
  for _, text in ipairs(conditions) do
    local condId, param = tostring(text):match("^(%d+):(%d+)$")
    if not condId then
      error("开放条件无法解析：" .. tostring(text))
    end
    if tonumber(condId) == CONDITION_LV then
      local actor = requireActor(profile)
      if actor.level < tonumber(param) then
        return false
      end
    else
      error("未识别的开放条件：" .. tostring(text))
    end
  end
  return true
end

local function requireConditionMet(profile, conditions, label)
  if not conditionsMet(profile, conditions) then
    error(label .. "未开放（等级不足）")
  end
end

local function parseRewardTuple(text)
  if type(text) ~= "string" then
    error("奖励必须是 type:itemId:count 字符串：" .. tostring(text))
  end
  local tupleType, itemId, count = text:match("^(%d+):(%d+):(%d+)$")
  if not tupleType then
    error("奖励无法按 type:itemId:count 解析：" .. tostring(text))
  end
  return tonumber(tupleType), tonumber(itemId), tonumber(count)
end

local function itemBalance(profile, itemId)
  local total = 0
  for _, item in ipairs(profile.items or {}) do
    if type(item) == "table" and item.itemId == itemId then
      total = total + (item.count or 0)
    end
  end
  return total
end

local function addItemById(profile, itemId, count)
  profile.items = profile.items or {}
  for _, item in ipairs(profile.items) do
    if type(item) == "table" and item.itemId == itemId then
      item.count = (item.count or 0) + count
      return item
    end
  end
  profile.nextItemUid = (profile.nextItemUid or 100000) + 1
  local stack = {
    itemUid = profile.nextItemUid,
    uin = profile.actor.uin,
    itemId = itemId,
    count = count,
    expireStamp = 0
  }
  table.insert(profile.items, stack)
  return stack
end

local function zeroItemById(profile, itemId)
  local changed = false
  for _, item in ipairs(profile.items or {}) do
    if type(item) == "table" and item.itemId == itemId and (item.count or 0) ~= 0 then
      item.count = 0
      changed = true
    end
  end
  return changed
end

-- 玩家经验（BaseItem.type=5，ProtoEnum.ITEM_TYPE.ROLE_EXP）入账号经验并按
-- BasePlayerLevelUp.next_exp 升级（与 ActorData.GetExpMax 同源）；无更高级配置视为满级
local function grantRoleExp(profile, count)
  local actor = requireActor(profile)
  if type(actor.exp) ~= "number" or actor.exp % 1 ~= 0 or actor.exp < 0 then
    error("玩家经验无效：" .. tostring(actor.exp))
  end
  actor.exp = actor.exp + count
  while true do
    local row = TableData.GetConfig(actor.level, "BasePlayerLevelUp")
    if not row or type(row.next_exp) ~= "number" or row.next_exp < 1 then
      break
    end
    if actor.exp < row.next_exp then
      break
    end
    actor.exp = actor.exp - row.next_exp
    actor.level = actor.level + 1
  end
end

-- 入账规则（依真实客户端与归档证据）：
-- 日/总活跃点（BaseFixed 70010017 的两个 ID）入背包作进度计数，不进弹窗 goods
--   （DailyTaskData.UpdateTaskReward 从弹窗剔除这两个 ID）；
-- 玩家经验（BaseItem.type=5）入账号经验，弹窗展示但无背包堆（真实账号余额恒 0）；
-- 公会经验（BaseItem.type=10，SID_GUILD_EXP）离线无公会不入账，弹窗也不展示
--   （GetItemTips 对 type=10 过滤）；其余物品入背包并展示
local function creditTuple(profile, tupleType, itemId, count, display)
  if tupleType ~= TUPLE_TYPE_ITEM then
    error("不支持的奖励类型：" .. tostring(tupleType) .. "（itemId=" .. tostring(itemId) .. "，仅支持普通物品）")
  end
  local itemConfig = requireConfig(itemId, "BaseItem")
  local dailyId, totalId = pointsItemIds()
  if itemId == dailyId or itemId == totalId then
    addItemById(profile, itemId, count)
    profile.itemsDirty = true
    return
  end
  if itemConfig.type == ITEM_TYPE_ROLE_EXP then
    grantRoleExp(profile, count)
    table.insert(display, {itemId = itemId, count = count, uid = 0})
    return
  end
  if itemConfig.type == ITEM_TYPE_GUILD_EXP then
    return
  end
  local stack = addItemById(profile, itemId, count)
  profile.itemsDirty = true
  table.insert(display, {itemId = itemId, count = count, uid = stack.itemUid})
end

local function creditRewardList(profile, rewards, display)
  if type(rewards) ~= "table" or #rewards == 0 then
    error("奖励配置为空")
  end
  for _, text in ipairs(rewards) do
    local tupleType, itemId, count = parseRewardTuple(text)
    if count < 1 then
      error("奖励数量无效：" .. tostring(text))
    end
    creditTuple(profile, tupleType, itemId, count, display)
  end
end

-- DropTuple 结构按 Proto 与客户端消费点核对：GetItemTips.Show 读 v.item.tupleType、
-- #v.changeItem（空则展示 v.item）、v.isNew
local function buildGoods(display)
  local order = {}
  local merged = {}
  for _, entry in ipairs(display) do
    local slot = merged[entry.itemId]
    if slot then
      slot.count = slot.count + entry.count
    else
      merged[entry.itemId] = {itemId = entry.itemId, count = entry.count, uid = entry.uid}
      table.insert(order, entry.itemId)
    end
  end
  local goods = {}
  for _, itemId in ipairs(order) do
    local entry = merged[itemId]
    table.insert(goods, {
      item = {
        tupleType = TUPLE_TYPE_ITEM,
        itemId = entry.itemId,
        count = entry.count,
        uid = entry.uid
      },
      changeItem = {},
      isNew = false
    })
  end
  return goods
end

local function targetRowsByType(wantedType)
  local configTable = TableData.GetTable("BaseTaskTarget")
  if type(configTable) ~= "table" then
    error("缺少 BaseTaskTarget 配置表")
  end
  local rows = {}
  for _, row in pairs(configTable) do
    if type(row) == "table" and row.type == wantedType then
      table.insert(rows, row)
    end
  end
  table.sort(rows, function(a, b) return a.index < b.index end)
  return rows
end

local function requireTargetRow(rewardId, wantedType, label)
  local row = TableData.GetConfig(rewardId, "BaseTaskTarget")
  if not row then
    error("未知" .. label .. "：" .. tostring(rewardId))
  end
  if row.type ~= wantedType then
    error(label .. "类型不符：" .. tostring(rewardId) .. "（type=" .. tostring(row.type) .. "）")
  end
  if type(row.unlock_points) ~= "number" then
    error("BaseTaskTarget 缺少 unlock_points：" .. tostring(rewardId))
  end
  if type(row.reward) ~= "table" or #row.reward == 0 then
    error("BaseTaskTarget 缺少 reward：" .. tostring(rewardId))
  end
  return row
end

local function claimedSet(list)
  local set = {}
  for _, id in ipairs(list or {}) do
    set[id] = true
  end
  return set
end

local function findSlotEntry(task, index)
  for _, entry in ipairs(task.taskList or {}) do
    if entry.index == index then
      return entry
    end
  end
  return nil
end

local function poolEntries(poolId)
  local pool = requireConfig(poolId, "BaseTaskPool")
  if type(pool.drop) ~= "string" then
    error("BaseTaskPool 缺少 drop：" .. tostring(poolId))
  end
  local entries = {}
  for token in string.gmatch(pool.drop, "[^|]+") do
    local dropType, taskId, count, weight = token:match("^(%d+):(%d+):(%d+):(%d+)$")
    if not dropType then
      error("BaseTaskPool.drop 无法解析：" .. tostring(token))
    end
    dropType = tonumber(dropType)
    if dropType ~= POOL_DROP_TASK then
      error("不支持的池条目类型：" .. tostring(token))
    end
    weight = tonumber(weight)
    if weight < 1 then
      error("BaseTaskPool 权重无效：" .. tostring(token))
    end
    table.insert(entries, {taskId = tonumber(taskId), weight = weight})
  end
  if #entries == 0 then
    error("BaseTaskPool 候选为空：" .. tostring(poolId))
  end
  return entries
end

local function splitmix64(value)
  local z = value + SPLITMIX_GAMMA
  z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
  z = (z ~ (z >> 27)) * 0x94D049BB133111EB
  return z ~ (z >> 31)
end

local function deriveSeed(profile)
  local actor = profile.actor or {}
  local text = "starfall-common-task:" .. tostring(actor.uin)
  local hash = FNV_OFFSET
  for index = 1, #text do
    hash = (hash ~ string.byte(text, index)) * FNV_PRIME
  end
  return hash
end

local function nextTaskUid(state)
  local uid = state.nextTaskUid
  if type(uid) ~= "number" or uid % 1 ~= 0 or uid < 1 then
    error("任务 uid 计数无效：" .. tostring(uid))
  end
  state.nextTaskUid = uid + 1
  return uid
end

local function maxTaskUid(taskList)
  local maxUid = 0
  for _, entry in ipairs(taskList or {}) do
    local uid = type(entry) == "table" and type(entry.task) == "table" and entry.task.uid or nil
    if type(uid) == "number" and uid > maxUid then
      maxUid = uid
    end
  end
  return maxUid
end

local function drawTaskId(state, candidates)
  local totalWeight = 0
  for _, candidate in ipairs(candidates) do
    totalWeight = totalWeight + candidate.weight
  end
  if type(state.taskSeed) ~= "number" then
    error("任务抽选种子无效：" .. tostring(state.taskSeed))
  end
  state.drawCount = (state.drawCount or 0) + 1
  local roll = (splitmix64(state.taskSeed + state.drawCount) & NON_NEGATIVE_MASK) % totalWeight
  for _, candidate in ipairs(candidates) do
    roll = roll - candidate.weight
    if roll < 0 then
      return candidate.taskId
    end
  end
  error("任务抽选越界")
end

local function assignInitialTasks(profile, task, state, now)
  for _, row in ipairs(commonRows()) do
    if conditionsMet(profile, row.open_condition) then
      local taskId = row.initial_task
      if type(taskId) ~= "number" then
        error("BaseTaskCommon 缺少 initial_task：" .. tostring(row.id))
      end
      requireConfig(taskId, "BaseTask")
      table.insert(task.taskList, {
        index = row.index,
        task = {
          uin = profile.actor.uin,
          uid = nextTaskUid(state),
          taskId = taskId,
          value = 0,
          startStamp = now,
          state = STATE_NORMAL
        }
      })
    end
  end
  table.sort(task.taskList, function(a, b) return a.index < b.index end)
  task.refreshStamp = now
end

-- 日重置（05:00 UTC+8 界）：清任务进度/状态与每日领奖、清零日活跃点、重置替换限额，
-- bump refreshStamp；保留 taskId（含被替换任务，真实归档 startStamp 长期不变证实）、
-- startStamp、totalRewards 与总活跃点（不清账号总进度）
local function applyDailyReset(profile, task, state, now)
  local dailyId = pointsItemIds()
  for _, entry in ipairs(task.taskList or {}) do
    if type(entry) == "table" and type(entry.task) == "table" then
      entry.task.value = 0
      entry.task.state = STATE_NORMAL
    end
  end
  task.dailyRewards = {}
  if zeroItemById(profile, dailyId) then
    profile.itemsDirty = true
  end
  state.replaceCounts = {}
  task.refreshStamp = now
  profile.commonTaskDirty = true
end

local function ensureCommonTask(profile, now)
  local changed = false
  local task = profile.commonTask
  if type(task) ~= "table" then
    task = {taskList = {}, dailyRewards = {}, totalRewards = {}, refreshStamp = 0}
    profile.commonTask = task
    changed = true
  end
  task.taskList = task.taskList or {}
  task.dailyRewards = task.dailyRewards or {}
  task.totalRewards = task.totalRewards or {}
  local state = profile.commonTaskState
  if type(state) ~= "table" then
    state = {
      dayKey = OfflineTime.day_key(task.refreshStamp or 0),
      taskSeed = deriveSeed(profile),
      drawCount = 0,
      nextTaskUid = maxTaskUid(task.taskList) + 1,
      replaceCounts = {},
      drawLog = {}
    }
    profile.commonTaskState = state
    changed = true
  end
  state.replaceCounts = state.replaceCounts or {}
  state.drawLog = state.drawLog or {}
  local today = OfflineTime.day_key(now)
  if state.dayKey ~= today then
    applyDailyReset(profile, task, state, now)
    state.dayKey = today
    changed = true
  end
  if #task.taskList == 0 then
    local assignable = false
    for _, row in ipairs(commonRows()) do
      if conditionsMet(profile, row.open_condition) then
        assignable = true
        break
      end
    end
    if assignable then
      assignInitialTasks(profile, task, state, now)
      profile.commonTaskDirty = true
      changed = true
    end
  end
  if changed then
    profile.commonTaskDirty = true
  end
  return changed
end

local function rewardTypeLabel(rewardType)
  if rewardType == REWARD_TYPE_TASK then
    return "任务奖励"
  end
  if rewardType == REWARD_TYPE_DAILY then
    return "日目标"
  end
  return "总目标"
end

function M.new(store, session, clock)
  if type(store) ~= "table" or type(store.settle_once) ~= "function" then
    error("OfflineTasks 需要带 settle_once 的存档 store")
  end
  if clock ~= nil and type(clock) ~= "function" then
    error("OfflineTasks clock 必须是函数：" .. tostring(clock))
  end
  local sessionKey = requireSession(store, session)
  local clockFn = clock or os.time
  local tasks = {handlers = {}}

  local function nowSeconds()
    local now = clockFn()
    if type(now) ~= "number" or now ~= now then
      error("clock 必须返回秒数：" .. tostring(now))
    end
    return math.floor(now)
  end

  local function settle(requestName, head, mutator)
    local key = "task:" .. requestName .. ":" .. sessionKey .. ":" .. requireSequence(head)
    local _, result = store.settle_once(key, mutator)
    return result
  end

  local function ensureDailyState(now)
    local profile = store.load()
    if type(profile) ~= "table" then
      error("没有可操作的任务存档")
    end
    if ensureCommonTask(profile, now) then
      store.save(profile)
    end
    return profile
  end

  local function requireCommonTask(profile)
    local task = profile.commonTask
    if type(task) ~= "table" then
      error("日常任务尚未初始化")
    end
    return task
  end

  local function applyTaskReward(profile, task, rewardId, display)
    local row = rowForIndex(rewardId)
    requireConditionMet(profile, row.open_condition, "日常任务")
    local slot = findSlotEntry(task, rewardId)
    if not slot then
      error("任务槽位不存在：" .. tostring(rewardId))
    end
    local state = slot.task.state or STATE_NORMAL
    if state == STATE_REWARD then
      error("任务奖励已领取：" .. tostring(rewardId))
    end
    if state ~= STATE_FINISHED then
      error("任务未完成：" .. tostring(rewardId))
    end
    creditRewardList(profile, row.reward, display)
    slot.task.state = STATE_REWARD
  end

  local function applyDailyTargetReward(profile, task, rewardId, display)
    requireConditionMet(profile, commonRows()[1].open_condition, "日常任务")
    local dailyId = pointsItemIds()
    local points = itemBalance(profile, dailyId)
    local claimed = claimedSet(task.dailyRewards)
    local toClaim = {}
    if rewardId == 0 then
      for _, row in ipairs(targetRowsByType(TARGET_TYPE_DAILY)) do
        if not claimed[row.id] and points >= row.unlock_points then
          table.insert(toClaim, row)
        end
      end
      if #toClaim == 0 then
        error("没有可领取的日目标奖励")
      end
    else
      local row = requireTargetRow(rewardId, TARGET_TYPE_DAILY, "日目标")
      if claimed[row.id] then
        error("日目标奖励已领取：" .. tostring(rewardId))
      end
      if points < row.unlock_points then
        error("日目标未达成：" .. tostring(rewardId) .. "（" .. points .. "<" .. row.unlock_points .. "）")
      end
      table.insert(toClaim, row)
    end
    for _, row in ipairs(toClaim) do
      creditRewardList(profile, row.reward, display)
      table.insert(task.dailyRewards, row.id)
    end
  end

  local function applyTotalTargetReward(profile, task, rewardId, display)
    requireConditionMet(profile, commonRows()[1].open_condition, "日常任务")
    if rewardId == 0 then
      error("总目标必须指定奖励 ID（原客户端无一键领取）")
    end
    local row = requireTargetRow(rewardId, TARGET_TYPE_TOTAL, "总目标")
    if type(row.phase) ~= "number" then
      error("BaseTaskTarget 缺少 phase：" .. tostring(rewardId))
    end
    local _, totalId = pointsItemIds()
    local points = itemBalance(profile, totalId)
    local claimed = claimedSet(task.totalRewards)
    if claimed[row.id] then
      error("总目标奖励已领取：" .. tostring(rewardId))
    end
    if points < row.unlock_points then
      error("总目标未达成：" .. tostring(rewardId) .. "（" .. points .. "<" .. row.unlock_points .. "）")
    end
    -- 与 DailyTaskData.GetAllRewardGroupByPhase 一致：低 phase 全部领完才解锁后续 phase
    for _, other in ipairs(targetRowsByType(TARGET_TYPE_TOTAL)) do
      if type(other.phase) == "number" and other.phase < row.phase and not claimed[other.id] then
        error("总目标阶段未解锁：" .. tostring(rewardId) .. "（先领取阶段 " .. other.phase .. "）")
      end
    end
    creditRewardList(profile, row.reward, display)
    table.insert(task.totalRewards, row.id)
  end

  local function applyReward(profile, rewardType, rewardId)
    local task = requireCommonTask(profile)
    local display = {}
    if rewardType == REWARD_TYPE_TASK then
      applyTaskReward(profile, task, rewardId, display)
    elseif rewardType == REWARD_TYPE_DAILY then
      applyDailyTargetReward(profile, task, rewardId, display)
    else
      applyTotalTargetReward(profile, task, rewardId, display)
    end
    profile.commonTaskDirty = true
    return {
      goods = buildGoods(display),
      dailyRewards = clone(task.dailyRewards),
      totalRewards = clone(task.totalRewards),
      taskList = clone(task.taskList),
      refreshStamp = task.refreshStamp or 0
    }
  end

  local function replaceCandidates(profile, task, slotIndex, currentTaskId)
    local row = rowForIndex(slotIndex)
    local assigned = {}
    for _, entry in ipairs(task.taskList or {}) do
      if entry.index ~= slotIndex and type(entry.task) == "table" then
        assigned[entry.task.taskId] = true
      end
    end
    local candidates = {}
    for _, entry in ipairs(poolEntries(row.pool_id)) do
      if entry.taskId ~= currentTaskId and not assigned[entry.taskId] then
        local taskConfig = requireConfig(entry.taskId, "BaseTask")
        if conditionsMet(profile, taskConfig.open_condition) then
          table.insert(candidates, entry)
        end
      end
    end
    return candidates
  end

  local function applyReplace(profile, index, refreshStamp, now)
    local task = requireCommonTask(profile)
    local state = profile.commonTaskState
    if type(state) ~= "table" then
      error("任务状态尚未初始化")
    end
    local row = rowForIndex(index)
    requireConditionMet(profile, row.open_condition, "日常任务")
    local slot = findSlotEntry(task, index)
    if not slot then
      error("任务槽位不存在：" .. tostring(index))
    end
    if refreshStamp ~= (task.refreshStamp or 0) then
      error("任务列表已刷新，请重新获取（refreshStamp 不一致）")
    end
    if (slot.task.state or STATE_NORMAL) ~= STATE_NORMAL then
      error("当前任务状态不可替换：" .. tostring(index))
    end
    local limit = replaceLimit(index)
    local used = state.replaceCounts[index] or 0
    if used >= limit then
      error("该任务今日替换次数已用完：" .. tostring(index) .. "（" .. used .. "/" .. limit .. "）")
    end
    local candidates = replaceCandidates(profile, task, index, slot.task.taskId)
    if #candidates == 0 then
      error("没有可替换的任务：" .. tostring(index))
    end
    local taskId = drawTaskId(state, candidates)
    slot.task = {
      uin = profile.actor.uin,
      uid = nextTaskUid(state),
      taskId = taskId,
      value = 0,
      startStamp = now,
      state = STATE_NORMAL
    }
    task.refreshStamp = now
    state.replaceCounts[index] = used + 1
    table.insert(state.drawLog, {
      slot = index,
      taskId = taskId,
      draw = state.drawCount,
      stamp = now
    })
    profile.commonTaskDirty = true
    return {
      taskList = clone(task.taskList),
      refreshStamp = task.refreshStamp
    }
  end

  function tasks.sync_time()
    local now = nowSeconds()
    local profile = store.load()
    if type(profile) ~= "table" then
      error("没有可同步的任务存档")
    end
    if ensureCommonTask(profile, now) then
      store.save(profile)
    end
    return clone(profile.commonTask)
  end

  function tasks.record_event(condition, itemId, count)
    if type(condition) ~= "number" or condition % 1 ~= 0 or condition < 1 then
      error("事件条件无效：" .. tostring(condition))
    end
    if itemId ~= nil and (type(itemId) ~= "number" or itemId % 1 ~= 0 or itemId < 1) then
      error("事件物品无效：" .. tostring(itemId))
    end
    if count == nil then
      count = 1
    end
    if type(count) ~= "number" or count % 1 ~= 0 or count < 1 then
      error("事件数量无效：" .. tostring(count))
    end
    if condition == CONDITION_CONSUME_ITEM and itemId == nil then
      error("消耗物品事件缺少 itemId")
    end
    local now = nowSeconds()
    local profile = store.load()
    if type(profile) ~= "table" then
      error("没有可记录的任务存档")
    end
    local changed = ensureCommonTask(profile, now)
    local result = {
      supported = SUPPORTED_CONDITIONS[condition] == true,
      advanced = {},
      finished = {}
    }
    if result.supported then
      local task = profile.commonTask
      for _, entry in ipairs((task and task.taskList) or {}) do
        local info = entry.task
        if type(info) == "table" and (info.state or STATE_NORMAL) == STATE_NORMAL then
          local taskConfig = requireConfig(info.taskId, "BaseTask")
          if taskConfig.task_condition == condition then
            local params = taskConfig.task_parameter
            if type(params) ~= "table" or type(params[1]) ~= "number" then
              error("BaseTask 缺少 task_parameter：" .. tostring(info.taskId))
            end
            local matches = true
            if condition == CONDITION_CONSUME_ITEM then
              matches = params[2] == itemId
            end
            if matches then
              local target = params[1]
              local value = math.min((info.value or 0) + count, target)
              if value ~= (info.value or 0) then
                info.value = value
                table.insert(result.advanced, info.taskId)
                if value >= target then
                  info.state = STATE_FINISHED
                  table.insert(result.finished, info.taskId)
                end
                changed = true
              end
            end
          end
        end
      end
      if changed then
        profile.commonTaskDirty = true
      end
    end
    if changed then
      store.save(profile)
    end
    return result
  end

  tasks.handlers.CommonTaskRewardReq = function(msg, head)
    if type(msg) ~= "table" then
      error("领奖请求为空")
    end
    local rewardType = msg.rewardType
    if type(rewardType) ~= "number" or rewardType % 1 ~= 0 then
      error("领奖类型无效：" .. tostring(rewardType))
    end
    if rewardType ~= REWARD_TYPE_TASK and rewardType ~= REWARD_TYPE_DAILY
        and rewardType ~= REWARD_TYPE_TOTAL then
      error("不支持的领奖类型：" .. tostring(rewardType) .. "（" .. rewardTypeLabel(rewardType) .. "）")
    end
    local rewardId = msg.rewardId
    if type(rewardId) ~= "number" or rewardId % 1 ~= 0 or rewardId < 0 then
      error("领奖编号无效：" .. tostring(rewardId))
    end
    local now = nowSeconds()
    ensureDailyState(now)
    return settle("CommonTaskRewardReq", head, function(profile)
      return applyReward(profile, rewardType, rewardId)
    end)
  end

  tasks.handlers.CommonTaskReplaceReq = function(msg, head)
    if type(msg) ~= "table" then
      error("替换请求为空")
    end
    local index = msg.index
    if type(index) ~= "number" or index % 1 ~= 0 or index < 1 then
      error("替换槽位无效：" .. tostring(index))
    end
    local refreshStamp = msg.refreshStamp
    if type(refreshStamp) == "string" then
      refreshStamp = tonumber(refreshStamp)
    end
    if type(refreshStamp) ~= "number" or refreshStamp % 1 ~= 0 or refreshStamp < 0 then
      error("替换 refreshStamp 无效：" .. tostring(msg.refreshStamp))
    end
    local now = nowSeconds()
    ensureDailyState(now)
    return settle("CommonTaskReplaceReq", head, function(profile)
      return applyReplace(profile, index, refreshStamp, now)
    end)
  end

  return tasks
end

return M
