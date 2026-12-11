local OfflineTime = require("OfflineTime")

local M = {}

local TUPLE_TYPE_ITEM = 1
local SIGN_IN_ACTIVITY_TYPE = 10118
local GUILD_SIGN_CONFIG_INDEX = 1
local GUILD_SIGN_CYCLE_DAYS = 7
local GUILD_SIGN_INITIAL_STAT = 10000
local ENERGY_OVERFLOW_CONFIG = 70010003
local ITEM_TYPE_ROLE_EXP = 5
local ITEM_TYPE_GUILD_EXP = 10
local INT32_MAX = 2147483647
local UTC8_OFFSET = 8 * 3600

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
    error("签到请求缺少 sequence，无法构造幂等键")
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
    error("签到会话 session 必须为正整数：" .. tostring(session))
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

local function requireConfigTable(tableName)
  if type(TableData) ~= "table" or type(TableData.GetTable) ~= "function" then
    error("缺少 TableData.GetTable")
  end
  local configTable = TableData.GetTable(tableName)
  if type(configTable) ~= "table" then
    error("缺少 " .. tableName .. " 配置表")
  end
  return configTable
end

local function requireActor(profile)
  local actor = profile.actor
  if type(actor) ~= "table" then
    error("存档缺少 actor")
  end
  return actor
end

local function parseTuple(text, label)
  if type(text) ~= "string" then
    error(label .. "必须是 type:itemId:count 字符串：" .. tostring(text))
  end
  local tupleType, itemId, count = text:match("^(%d+):(%d+):(%d+)$")
  if not tupleType then
    error(label .. "无法按 type:itemId:count 解析：" .. tostring(text))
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

local function deductByItemId(profile, itemId, amount)
  local remaining = amount
  for _, item in ipairs(profile.items or {}) do
    if remaining <= 0 then
      break
    end
    if type(item) == "table" and item.itemId == itemId then
      local take = math.min(item.count or 0, remaining)
      item.count = (item.count or 0) - take
      remaining = remaining - take
    end
  end
  if remaining > 0 then
    error("余额不足：" .. tostring(itemId))
  end
end

-- 玩家经验（BaseItem.type=5）入账号经验并按 BasePlayerLevelUp.next_exp 升级，
-- 与 OfflineTasks/真实 ActorData.GetExpMax 同源；无更高级配置视为满级
local function grantRoleExp(profile, count)
  local actor = requireActor(profile)
  if type(actor.level) ~= "number" or actor.level % 1 ~= 0 or actor.level < 1 then
    error("玩家等级无效：" .. tostring(actor.level))
  end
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

-- 入账规则与 OfflineTasks 一致：tupleType 仅支持普通物品；玩家经验入账号经验、
-- 展示但无背包堆（uid=0）；公会经验（BaseItem.type=10）离线无公会不入账也不展示
-- （GetItemTips 对 type=10 过滤）；其余物品并入已有堆或开新堆（合法 uin/itemUid）
local function creditRewards(profile, rewardTexts, display)
  if type(rewardTexts) ~= "table" or #rewardTexts == 0 then
    error("奖励配置为空")
  end
  for _, text in ipairs(rewardTexts) do
    local tupleType, itemId, count = parseTuple(text, "奖励")
    if count < 1 then
      error("奖励数量无效：" .. tostring(text))
    end
    if tupleType ~= TUPLE_TYPE_ITEM then
      error("不支持的奖励类型：" .. tostring(tupleType) .. "（itemId=" .. tostring(itemId) .. "，仅支持普通物品）")
    end
    local itemConfig = requireConfig(itemId, "BaseItem")
    if itemConfig.type == ITEM_TYPE_ROLE_EXP then
      grantRoleExp(profile, count)
      table.insert(display, {itemId = itemId, count = count, uid = 0})
    elseif itemConfig.type ~= ITEM_TYPE_GUILD_EXP then
      local stack = addItemById(profile, itemId, count)
      profile.itemsDirty = true
      table.insert(display, {itemId = itemId, count = count, uid = stack.itemUid})
    end
  end
end

local function deductCosts(profile, costTexts)
  if type(costTexts) ~= "table" or #costTexts == 0 then
    error("缺少补领消耗配置（不免费补领）")
  end
  local costs = {}
  local order = {}
  for _, text in ipairs(costTexts) do
    local tupleType, itemId, count = parseTuple(text, "消耗")
    if tupleType ~= TUPLE_TYPE_ITEM then
      error("不支持的消耗类型：" .. tostring(tupleType) .. "（itemId=" .. tostring(itemId) .. "）")
    end
    if count < 1 then
      error("消耗数量无效：" .. tostring(text))
    end
    if not costs[itemId] then
      table.insert(order, itemId)
    end
    costs[itemId] = (costs[itemId] or 0) + count
  end
  for _, itemId in ipairs(order) do
    if itemBalance(profile, itemId) < costs[itemId] then
      error("余额不足：" .. tostring(itemId) .. " 需要 " .. tostring(costs[itemId]))
    end
  end
  for _, itemId in ipairs(order) do
    deductByItemId(profile, itemId, costs[itemId])
  end
  profile.itemsDirty = true
end

local function mergeDisplay(display)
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
  local result = {}
  for _, itemId in ipairs(order) do
    table.insert(result, merged[itemId])
  end
  return result
end

local function toItemTuples(display)
  local tuples = {}
  for _, entry in ipairs(mergeDisplay(display)) do
    table.insert(tuples, {
      tupleType = TUPLE_TYPE_ITEM,
      itemId = entry.itemId,
      count = entry.count,
      uid = entry.uid
    })
  end
  return tuples
end

local function toDropTuples(display)
  local drops = {}
  for _, entry in ipairs(mergeDisplay(display)) do
    table.insert(drops, {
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
  return drops
end

local function energyItemId()
  if type(COMMON_ITEM_ID) ~= "table" or type(COMMON_ITEM_ID.ENERGY) ~= "number" then
    error("缺少 COMMON_ITEM_ID.ENERGY 定义")
  end
  return COMMON_ITEM_ID.ENERGY
end

-- BaseFixed 70010003 = 体力溢出上限（真实值 1650，EnergyWindow/ScheduleWindow 同源）
local function overflowLimit()
  local fixed = requireConfig(ENERGY_OVERFLOW_CONFIG, "BaseFixed")
  if type(fixed.int_value) ~= "number" or fixed.int_value % 1 ~= 0 or fixed.int_value < 0 then
    error("BaseFixed 溢出上限无效：" .. ENERGY_OVERFLOW_CONFIG)
  end
  return fixed.int_value
end

-- 时段按 UTC+8 墙钟 HHMM 数值比较，与 DailySupplyMgr.CompareWithServerStamp 一致
-- （只比到分钟；cutoff=2400 恒大于当日任何时刻）
local function minuteOfDay(now)
  return tonumber(os.date("!%H%M", now + UTC8_OFFSET))
end

local function windowSegments(conf)
  if type(conf.time) ~= "table" or #conf.time == 0 then
    error("BaseActivityVitGet 缺少时段：" .. tostring(conf.id))
  end
  local segments = {}
  for _, text in ipairs(conf.time) do
    local startHm, cutoffHm = tostring(text):match("^(%d+):(%d+)$")
    startHm = tonumber(startHm)
    cutoffHm = tonumber(cutoffHm)
    if not startHm or not cutoffHm or startHm < 0 or cutoffHm > 2400 or startHm >= cutoffHm then
      error("BaseActivityVitGet 时段无法解析：" .. tostring(text))
    end
    table.insert(segments, {startHm = startHm, cutoffHm = cutoffHm})
  end
  return segments
end

-- 窗口内：任一段 start <= now < cutoff（DailySupplyMgr.InTime）
local function inWindow(conf, now)
  local hm = minuteOfDay(now)
  for _, segment in ipairs(windowSegments(conf)) do
    if segment.startHm <= hm and hm < segment.cutoffHm then
      return true
    end
  end
  return false
end

-- 错过当日时段：任一段 cutoff < now（DailySupplyMgr.IsOverdue，恰好等于 cutoff 不算错过）
local function isOverdue(conf, now)
  local hm = minuteOfDay(now)
  for _, segment in ipairs(windowSegments(conf)) do
    if segment.cutoffHm < hm then
      return true
    end
  end
  return false
end

local function activityConfig(activityId)
  local config = requireConfig(activityId, "BaseActivity")
  if config.type ~= SIGN_IN_ACTIVITY_TYPE then
    error("不是签到活动（BaseActivity.type=" .. tostring(config.type) .. "）：" .. tostring(activityId))
  end
  local checkType = tonumber(config.parameter)
  if not checkType then
    error("BaseActivity.parameter 无法对应 BaseActivityCheckIn：" .. tostring(config.parameter))
  end
  return config, checkType
end

-- BaseActivity.parameter -> BaseActivityCheckIn.type，按 day 升序（SignData.GetSignData 同源）
local function checkInRows(checkType)
  local rows = {}
  for _, row in pairs(requireConfigTable("BaseActivityCheckIn")) do
    if type(row) == "table" and row.type == checkType then
      table.insert(rows, row)
    end
  end
  table.sort(rows, function(a, b) return a.day < b.day end)
  if #rows == 0 then
    error("缺少 BaseActivityCheckIn 配置行：type=" .. tostring(checkType))
  end
  return rows
end

-- BaseActivitySignIn 按 index=1 行发奖（真实配置仅 70060101，任务指定按该行；
-- 周期数只在 signStat 中累计，更高周期仍按此基准行，见协议差异说明）
local function guildSignRow()
  for _, row in pairs(requireConfigTable("BaseActivitySignIn")) do
    if type(row) == "table" and row.index == GUILD_SIGN_CONFIG_INDEX then
      if type(row.reward) ~= "table" or #row.reward < GUILD_SIGN_CYCLE_DAYS then
        error("BaseActivitySignIn 奖励不足 " .. GUILD_SIGN_CYCLE_DAYS .. " 天：" .. tostring(row.id))
      end
      return row
    end
  end
  error("缺少 BaseActivitySignIn 配置行：index=" .. GUILD_SIGN_CONFIG_INDEX)
end

local function vitGetConfig(rewardId)
  return requireConfig(rewardId, "BaseActivityVitGet")
end

local function vitGetRows()
  local rows = {}
  for _, row in pairs(requireConfigTable("BaseActivityVitGet")) do
    if type(row) == "table" and type(row.id) == "number" then
      table.insert(rows, row)
    end
  end
  table.sort(rows, function(a, b) return a.id < b.id end)
  if #rows == 0 then
    error("BaseActivityVitGet 配置为空")
  end
  return rows
end

-- 活动签到日界 bookkeeping：首见只记录日键（保留归档 isTodaySignIn 原样），
-- 日键变化才复位 isTodaySignIn；归档本身是历史快照，不伪装在线状态
local function syncSignInDay(profile, entry, dayKey)
  local state = profile.signInState
  if type(state) ~= "table" then
    state = {}
    profile.signInState = state
  end
  local key = tostring(entry.baseInfo.activityId)
  local stored = state[key]
  if stored == nil then
    state[key] = {dayKey = dayKey}
    return true
  end
  if stored.dayKey ~= dayKey then
    stored.dayKey = dayKey
    if entry.isTodaySignIn then
      entry.isTodaySignIn = false
      profile.activityDirty = true
    end
    return true
  end
  return false
end

local function validateActorSignIn(info)
  if type(info.signStat) ~= "number" or info.signStat % 1 ~= 0 then
    error("公会签到 signStat 存档无效：" .. tostring(info.signStat))
  end
  if info.signStat < GUILD_SIGN_INITIAL_STAT then
    error("公会签到 signStat 存档无效（cycle 从 1 开始）：" .. tostring(info.signStat))
  end
  if info.signStat % 10000 > GUILD_SIGN_CYCLE_DAYS then
    error("公会签到 signStat 存档无效（周期内天数超 " .. GUILD_SIGN_CYCLE_DAYS .. "）：" .. tostring(info.signStat))
  end
  if info.isTodaySignIn ~= nil and type(info.isTodaySignIn) ~= "boolean" then
    error("公会签到 isTodaySignIn 存档无效：" .. tostring(info.isTodaySignIn))
  end
  if info.allDay ~= nil and (type(info.allDay) ~= "number" or info.allDay % 1 ~= 0 or info.allDay < 0) then
    error("公会签到 allDay 存档无效：" .. tostring(info.allDay))
  end
end

local function syncActorSignInDay(profile, info, dayKey)
  local state = profile.actorSignInState
  if type(state) ~= "table" then
    state = {}
    profile.actorSignInState = state
  end
  if state.dayKey == nil then
    state.dayKey = dayKey
    return true
  end
  if state.dayKey ~= dayKey then
    state.dayKey = dayKey
    info.isTodaySignIn = false
    local done = info.signStat % 10000
    if done >= GUILD_SIGN_CYCLE_DAYS then
      info.signStat = info.signStat - done + 10000
    end
    profile.actorSignInDirty = true
    return true
  end
  return false
end

local function validateSupply(supply)
  if supply.rewarded == nil then
    supply.rewarded = {}
  end
  if type(supply.rewarded) ~= "table" then
    error("补给 rewarded 存档无效：" .. tostring(supply.rewarded))
  end
  for _, id in ipairs(supply.rewarded) do
    if type(id) ~= "number" or id % 1 ~= 0 then
      error("补给 rewarded 存档无效：" .. tostring(id))
    end
  end
end

local function syncSupplyDay(profile, dayKey)
  local state = profile.supplyState
  if type(state) ~= "table" then
    state = {}
    profile.supplyState = state
  end
  if state.dayKey == nil then
    state.dayKey = dayKey
    return true
  end
  if state.dayKey ~= dayKey then
    state.dayKey = dayKey
    profile.supply.rewarded = {}
    profile.supplyDirty = true
    return true
  end
  return false
end

local function applyActivitySignIn(profile, activityId, now, dayKey)
  local all = profile.activityAll
  if type(all) ~= "table" or type(all.signInAct) ~= "table" then
    error("存档缺少活动签到数据（不伪造在线活动列表）")
  end
  local entry
  for _, candidate in ipairs(all.signInAct) do
    if type(candidate) == "table" and type(candidate.baseInfo) == "table"
        and candidate.baseInfo.activityId == activityId then
      entry = candidate
      break
    end
  end
  if not entry then
    error("未知活动签到：" .. tostring(activityId))
  end
  local _, checkType = activityConfig(activityId)
  local startStamp = entry.baseInfo.startStamp or 0
  local endStamp = entry.baseInfo.endStamp or 0
  if type(startStamp) ~= "number" or type(endStamp) ~= "number" then
    error("活动起止存档无效：" .. tostring(activityId))
  end
  if startStamp > 0 and startStamp > now then
    error("活动未开始（本地历史快照，不伪装在线）：" .. tostring(activityId))
  end
  if endStamp > 0 and endStamp <= now then
    error("活动已结束（本地历史快照，离线不可签到）：" .. tostring(activityId))
  end
  if type(entry.curDay) ~= "number" or entry.curDay % 1 ~= 0 or entry.curDay < 0 then
    error("活动签到进度存档无效：" .. tostring(entry.curDay))
  end
  syncSignInDay(profile, entry, dayKey)
  if entry.isTodaySignIn == true then
    error("今日已签到：" .. tostring(activityId))
  end
  local rows = checkInRows(checkType)
  local day = entry.curDay + 1
  local row = rows[day]
  if not row then
    error("签到奖励已全部领完：" .. tostring(activityId) .. "（" .. tostring(entry.curDay) .. "/" .. tostring(#rows) .. "）")
  end
  local display = {}
  creditRewards(profile, row.reward, display)
  entry.curDay = day
  entry.isTodaySignIn = true
  profile.activityDirty = true
  return {
    rewards = toItemTuples(display),
    signInAct = clone(entry)
  }
end

local function applyActorSignIn(profile, dayKey)
  local info = profile.actorSignIn
  if info == nil then
    -- 本地模拟：与真实新档归档一致从 cycle=1 day=1 开始，不伪造真人公会行为
    info = {signStat = GUILD_SIGN_INITIAL_STAT, isTodaySignIn = false, allDay = 0}
    profile.actorSignIn = info
    profile.actorSignInDirty = true
  end
  validateActorSignIn(info)
  if info.isTodaySignIn == nil then
    info.isTodaySignIn = false
  end
  if info.allDay == nil then
    info.allDay = 0
  end
  syncActorSignInDay(profile, info, dayKey)
  if info.isTodaySignIn then
    error("今日已公会签到")
  end
  local done = info.signStat % 10000
  if done >= GUILD_SIGN_CYCLE_DAYS then
    error("公会签到周期存档无效（当日周期已完成）：" .. tostring(info.signStat))
  end
  local index = done + 1
  local row = guildSignRow()
  local display = {}
  creditRewards(profile, {row.reward[index]}, display)
  info.signStat = info.signStat + 1
  info.isTodaySignIn = true
  info.allDay = info.allDay + 1
  profile.actorSignInDirty = true
  local tuples = toItemTuples(display)
  return {
    signStat = info.signStat,
    isTodaySignIn = true,
    reward = tuples[1],
    allDay = info.allDay
  }
end

local function applyRewardSupply(profile, rewardId, isRedeem, now, dayKey)
  local supply = profile.supply
  if supply == nil then
    supply = {rewarded = {}}
    profile.supply = supply
    profile.supplyDirty = true
  end
  validateSupply(supply)
  syncSupplyDay(profile, dayKey)
  local claimed = {}
  for _, id in ipairs(supply.rewarded) do
    claimed[id] = true
  end
  local toGrant = {}
  local redeemRow
  if rewardId == 0 then
    if isRedeem then
      error("一键领取不支持补领（isRedeem 需指定具体奖励）")
    end
    for _, row in ipairs(vitGetRows()) do
      if not claimed[row.id] and inWindow(row, now) then
        table.insert(toGrant, row)
      end
    end
    if #toGrant == 0 then
      error("没有可领取的时段补给")
    end
  else
    local conf = vitGetConfig(rewardId)
    if claimed[rewardId] then
      error("补给已领取：" .. tostring(rewardId))
    end
    if inWindow(conf, now) then
      table.insert(toGrant, conf)
    else
      if not isRedeem then
        error("不在领取时段：" .. tostring(rewardId) .. "（错过当日时段需 isRedeem 补领）")
      end
      if not isOverdue(conf, now) then
        error("未错过当日时段，不可补领：" .. tostring(rewardId))
      end
      table.insert(toGrant, conf)
      redeemRow = conf
    end
  end
  local energyId = energyItemId()
  local limit = overflowLimit()
  local energyGain = 0
  for _, row in ipairs(toGrant) do
    if type(row.reward) ~= "table" or #row.reward == 0 then
      error("BaseActivityVitGet 缺少奖励：" .. tostring(row.id))
    end
    for _, text in ipairs(row.reward) do
      local tupleType, itemId, count = parseTuple(text, "奖励")
      if tupleType == TUPLE_TYPE_ITEM and itemId == energyId then
        energyGain = energyGain + count
      end
    end
  end
  local balance = itemBalance(profile, energyId)
  if energyGain > 0 and balance + energyGain > limit then
    error("体力超溢出上限：" .. tostring(balance) .. "+" .. tostring(energyGain) .. ">" .. tostring(limit))
  end
  if redeemRow then
    deductCosts(profile, redeemRow.extra_cost)
  end
  local display = {}
  for _, row in ipairs(toGrant) do
    creditRewards(profile, row.reward, display)
  end
  for _, row in ipairs(toGrant) do
    table.insert(supply.rewarded, row.id)
  end
  profile.supplyDirty = true
  return {
    reward = toDropTuples(display),
    rewarded = clone(supply.rewarded)
  }
end

function M.new(store, session, clock)
  if type(store) ~= "table" or type(store.settle_once) ~= "function" then
    error("OfflineSupplies 需要带 settle_once 的存档 store")
  end
  if clock ~= nil and type(clock) ~= "function" then
    error("OfflineSupplies clock 必须是函数：" .. tostring(clock))
  end
  local sessionKey = requireSession(store, session)
  local clockFn = clock or os.time
  local supplies = {handlers = {}}

  local function nowSeconds()
    local now = clockFn()
    if type(now) ~= "number" or now ~= now then
      error("clock 必须返回秒数：" .. tostring(now))
    end
    return math.floor(now)
  end

  -- 业务身份 = 请求对象（activityId/rewardId）+ 签到周期日/奖励日（dayKey）+ session/sequence；
  -- 跨日同 sequence 属新业务，新 session 同日由业务状态（isTodaySignIn/rewarded）拒绝重发
  local function settle(requestName, head, suffix, mutator)
    local key = "sign:" .. requestName .. ":" .. sessionKey .. ":" .. requireSequence(head) .. suffix
    local _, result = store.settle_once(key, mutator)
    return result
  end

  supplies.handlers.ActivitySignInReq = function(msg, head)
    if type(msg) ~= "table" then
      error("活动签到请求为空")
    end
    local activityId = msg.activityId
    if type(activityId) ~= "number" or activityId % 1 ~= 0 or activityId < 1 or activityId > INT32_MAX then
      error("活动签到 activityId 非法：" .. tostring(activityId))
    end
    local now = nowSeconds()
    local dayKey = OfflineTime.day_key(now)
    return settle("ActivitySignInReq", head,
      ":act=" .. tostring(activityId) .. ":day=" .. dayKey,
      function(profile)
        return applyActivitySignIn(profile, activityId, now, dayKey)
      end)
  end

  supplies.handlers.ActorSignInReq = function(msg, head)
    if msg ~= nil and type(msg) ~= "table" then
      error("公会签到请求无效")
    end
    local now = nowSeconds()
    local dayKey = OfflineTime.day_key(now)
    return settle("ActorSignInReq", head, ":day=" .. dayKey, function(profile)
      return applyActorSignIn(profile, dayKey)
    end)
  end

  supplies.handlers.RewardSupplyReq = function(msg, head)
    if type(msg) ~= "table" then
      error("补给请求为空")
    end
    local rewardId = msg.rewardId
    if type(rewardId) ~= "number" or rewardId % 1 ~= 0 or rewardId < 0 or rewardId > INT32_MAX then
      error("补给 rewardId 非法：" .. tostring(rewardId))
    end
    if msg.isRedeem ~= nil and type(msg.isRedeem) ~= "boolean" then
      error("补给 isRedeem 必须是布尔值：" .. tostring(msg.isRedeem))
    end
    local isRedeem = msg.isRedeem == true
    local now = nowSeconds()
    local dayKey = OfflineTime.day_key(now)
    return settle("RewardSupplyReq", head,
      ":day=" .. dayKey .. ":reward=" .. tostring(rewardId),
      function(profile)
        return applyRewardSupply(profile, rewardId, isRedeem, now, dayKey)
      end)
  end

  -- 跨日复位（05:00 UTC+8 日界）：只整理已存在的状态，不凭空伪造活动/公会/补给数据
  function supplies.sync_time()
    local now = nowSeconds()
    local dayKey = OfflineTime.day_key(now)
    local profile = store.load()
    if type(profile) ~= "table" then
      error("没有可同步的签到存档")
    end
    local changed = false
    local all = profile.activityAll
    if type(all) == "table" and type(all.signInAct) == "table" then
      for _, entry in ipairs(all.signInAct) do
        if type(entry) == "table" and type(entry.baseInfo) == "table"
            and type(entry.baseInfo.activityId) == "number" then
          if syncSignInDay(profile, entry, dayKey) then
            changed = true
          end
        end
      end
    end
    if type(profile.actorSignIn) == "table" then
      validateActorSignIn(profile.actorSignIn)
      if syncActorSignInDay(profile, profile.actorSignIn, dayKey) then
        changed = true
      end
    end
    if type(profile.supply) == "table" then
      validateSupply(profile.supply)
      if syncSupplyDay(profile, dayKey) then
        changed = true
      end
    end
    if changed then
      store.save(profile)
    end
    return changed
  end

  return supplies
end

return M
