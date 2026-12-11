local OfflineTime = require("OfflineTime")

local M = {}

local RECOVER_RATE_CONFIG = 70010002
local ENERGY_OVERFLOW_CONFIG = 70010003
local ENERGY_TIMES_TYPE = 1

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
    error("体力请求缺少 sequence，无法构造幂等键")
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
    error("体力会话 session 必须为正整数：" .. tostring(session))
  end
  return session
end

local function normalizeUid(value)
  if type(value) == "number" then
    local integer = math.tointeger(value)
    if not integer then
      return nil
    end
    return string.format("%d", integer)
  end
  if type(value) == "string" then
    local digits = value:match("^(%d+)$")
    if not digits then
      return nil
    end
    local integer = math.tointeger(tonumber(digits))
    if integer then
      return string.format("%d", integer)
    end
    return digits
  end
  return nil
end

local function energyItemId()
  if type(COMMON_ITEM_ID) ~= "table" or type(COMMON_ITEM_ID.ENERGY) ~= "number" then
    error("缺少 COMMON_ITEM_ID.ENERGY 定义")
  end
  return COMMON_ITEM_ID.ENERGY
end

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tableName .. " 配置：" .. tostring(id))
  end
  return config
end

local function recoverRate()
  local fixed = requireConfig(RECOVER_RATE_CONFIG, "BaseFixed")
  if type(fixed.int_value) ~= "number" or fixed.int_value % 1 ~= 0 or fixed.int_value < 1 then
    error("BaseFixed 恢复速率无效：" .. RECOVER_RATE_CONFIG)
  end
  return fixed.int_value
end

local function overflowLimit()
  local fixed = requireConfig(ENERGY_OVERFLOW_CONFIG, "BaseFixed")
  if type(fixed.int_value) ~= "number" or fixed.int_value % 1 ~= 0 or fixed.int_value < 0 then
    error("BaseFixed 溢出上限无效：" .. ENERGY_OVERFLOW_CONFIG)
  end
  return fixed.int_value
end

local function maxEnergy(profile)
  local level = type(profile.actor) == "table" and profile.actor.level or nil
  if type(level) ~= "number" or level % 1 ~= 0 or level < 1 then
    error("玩家等级无效：" .. tostring(level))
  end
  local row = requireConfig(level, "BasePlayerLevelUp")
  if type(row.max_energy) ~= "number" or row.max_energy % 1 ~= 0 or row.max_energy < 0 then
    error("BasePlayerLevelUp 缺少 max_energy：" .. tostring(level))
  end
  return row.max_energy
end

local function buyTimeRows()
  if type(TableData) ~= "table" or type(TableData.GetTable) ~= "function" then
    error("缺少 TableData.GetTable")
  end
  local configTable = TableData.GetTable("BaseBuyTime")
  if type(configTable) ~= "table" then
    error("缺少 BaseBuyTime 配置表")
  end
  local rows = {}
  for _, row in pairs(configTable) do
    if type(row) == "table" and row.type == ENERGY_TIMES_TYPE then
      table.insert(rows, row)
    end
  end
  if #rows == 0 then
    error("BaseBuyTime 缺少 type=1 购买行")
  end
  return rows
end

local function maxBuyTimes()
  local finish = 0
  for _, row in ipairs(buyTimeRows()) do
    if type(row.finish) == "number" and row.finish > finish then
      finish = row.finish
    end
  end
  if finish < 1 then
    error("BaseBuyTime type=1 购买行缺少 finish")
  end
  return finish
end

local function buyRowFor(buyNumber)
  for _, row in ipairs(buyTimeRows()) do
    if type(row.start) == "number" and type(row.finish) == "number"
        and row.start <= buyNumber and buyNumber <= row.finish then
      return row
    end
  end
  error("BaseBuyTime 缺少购买阶梯：" .. tostring(buyNumber))
end

local function splitEntry(text)
  if type(text) ~= "string" then
    return nil
  end
  local parts = {}
  for token in string.gmatch(text, "[^:]+") do
    table.insert(parts, token)
  end
  if #parts ~= 3 then
    return nil
  end
  local itemId = tonumber(parts[2])
  local count = tonumber(parts[3])
  if not itemId or not count then
    return nil
  end
  return {itemId = itemId, count = count}
end

local function buyCostAndReward(row)
  if type(row.cost) ~= "table" or #row.cost == 0 then
    error("BaseBuyTime 缺少 cost：" .. tostring(row.id))
  end
  local costs = {}
  for _, text in ipairs(row.cost) do
    local entry = splitEntry(text)
    if not entry then
      error("BaseBuyTime cost 无法解析：" .. tostring(text))
    end
    costs[entry.itemId] = (costs[entry.itemId] or 0) + entry.count
  end
  if type(row.reward) ~= "table" or #row.reward == 0 then
    error("BaseBuyTime 缺少 reward：" .. tostring(row.id))
  end
  local energyId = energyItemId()
  local reward = 0
  for _, text in ipairs(row.reward) do
    local entry = splitEntry(text)
    if not entry then
      error("BaseBuyTime reward 无法解析：" .. tostring(text))
    end
    if entry.itemId ~= energyId then
      error("BaseBuyTime 奖励不是体力：" .. tostring(text))
    end
    reward = reward + entry.count
  end
  return costs, reward
end

local function exchangeRate(itemId)
  local config = requireConfig(itemId, "BaseItem")
  local energyId = energyItemId()
  if type(config.view_item) == "table" then
    for _, text in ipairs(config.view_item) do
      local entry = splitEntry(text)
      if entry and entry.itemId == energyId then
        return entry.count
      end
    end
  end
  error("道具不能兑换体力：" .. tostring(itemId))
end

local function ownedEnergyRow(profile, item)
  local owner = item.uin == nil and 0 or math.tointeger(item.uin)
  return (owner == 0 or owner and owner > 0 and owner == math.tointeger(profile.actor.uin))
    and (item.expireStamp == nil or math.tointeger(item.expireStamp) == 0)
end

local function energyCount(profile)
  local energyId = energyItemId()
  local total = 0
  for _, item in ipairs(profile.items or {}) do
    if type(item) == "table" and item.itemId == energyId and ownedEnergyRow(profile, item) then
      total = total + (item.count or 0)
    end
  end
  return total
end

local function itemCountById(profile, itemId)
  local total = 0
  for _, item in ipairs(profile.items or {}) do
    if type(item) == "table" and item.itemId == itemId then
      total = total + (item.count or 0)
    end
  end
  return total
end

local function addEnergy(profile, amount)
  if amount <= 0 then
    return
  end
  local energyId = energyItemId()
  profile.items = profile.items or {}
  for _, item in ipairs(profile.items) do
    if type(item) == "table" and item.itemId == energyId and ownedEnergyRow(profile, item)
        and math.tointeger(item.itemUid) and math.tointeger(item.itemUid) > 0 then
      item.count = (item.count or 0) + amount
      profile.itemsDirty = true
      return item
    end
  end
  local nextUid = math.tointeger(profile.nextItemUid or 100000)
  assert(nextUid and nextUid >= 0, "体力物品UID无效")
  local used = {}
  for _, row in ipairs(profile.items) do
    local uid = math.tointeger(row.itemUid)
    if uid then used[uid] = true end
  end
  repeat
    assert(nextUid < math.maxinteger, "体力物品UID已到上限")
    nextUid = nextUid + 1
  until not used[nextUid]
  profile.nextItemUid = nextUid
  local item = {
    itemUid = profile.nextItemUid,
    uin = profile.actor.uin,
    itemId = energyId,
    count = amount,
    expireStamp = 0
  }
  table.insert(profile.items, item)
  profile.itemsDirty = true
  return item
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
  profile.itemsDirty = true
end

local function findItemByUid(items, uid)
  for _, item in ipairs(items or {}) do
    if type(item) == "table" and normalizeUid(item.itemUid) == uid then
      return item
    end
  end
  return nil
end

local function currentBuyTimes(profile)
  local times = profile.energyRecover
  if times == nil then
    return 0
  end
  if type(times) ~= "number" or times % 1 ~= 0 or times < 0 then
    error("体力购买次数存档无效：" .. tostring(times))
  end
  return times
end

-- 购买次数 05:00（UTC+8）日重置：首次同步只记录日界不清既有次数；跨日界归零并推进日界，
-- 体力数量与 energyState 恢复计时不动
local function settleDailyReset(profile, now)
  local today = OfflineTime.day_key(now)
  local recorded = profile.energyRecoverDay
  if recorded == nil then
    profile.energyRecoverDay = today
    return true
  end
  if type(recorded) ~= "string" or recorded == "" then
    error("体力购买日界存档无效：" .. tostring(recorded))
  end
  if recorded == today then
    return false
  end
  profile.energyRecoverDay = today
  if currentBuyTimes(profile) > 0 then
    profile.energyRecover = 0
  end
  return true
end

local function settleRecovery(profile, now)
  local limit = maxEnergy(profile)
  local rate = recoverRate()
  local count = energyCount(profile)
  local state = profile.energyState
  if count >= limit then
    if type(state) == "table" and (state.nextRecoverStamp or 0) > 0 then
      state.nextRecoverStamp = 0
      state.recoverDoneStamp = now
      state.lastSettleStamp = now
      return count, limit, true
    end
    return count, limit, false
  end
  if type(state) ~= "table" or (state.nextRecoverStamp or 0) <= 0 then
    profile.energyState = {
      lastSettleStamp = now,
      nextRecoverStamp = now + rate,
      recoverDoneStamp = 0
    }
    return count, limit, true
  end
  local nextStamp = state.nextRecoverStamp
  if nextStamp > now then
    return count, limit, false
  end
  local gained = math.floor((now - nextStamp) / rate) + 1
  local room = limit - count
  if gained > room then
    gained = room
  end
  addEnergy(profile, gained)
  count = count + gained
  if count >= limit then
    state.nextRecoverStamp = 0
    state.recoverDoneStamp = nextStamp + (gained - 1) * rate
  else
    state.nextRecoverStamp = nextStamp + gained * rate
  end
  state.lastSettleStamp = now
  return count, limit, true
end

local function buildInfo(profile, count, limit)
  local rate = recoverRate()
  local state = type(profile.energyState) == "table" and profile.energyState or nil
  local nextStamp = 0
  local doneStamp = 0
  if count < limit and state and (state.nextRecoverStamp or 0) > 0 then
    nextStamp = state.nextRecoverStamp
    doneStamp = nextStamp + (limit - count - 1) * rate
  elseif state then
    doneStamp = state.recoverDoneStamp or 0
  end
  return {
    curEnergy = count,
    energyRecoverLimit = limit,
    curBuyTimes = currentBuyTimes(profile),
    maxBuyTimes = maxBuyTimes(),
    nextRecoverStamp = nextStamp,
    recoverDoneStamp = doneStamp
  }
end

function M.new(store, session, clock)
  if type(store) ~= "table" or type(store.settle_once) ~= "function" then
    error("OfflineEnergy 需要带 settle_once 的存档 store")
  end
  if clock ~= nil and type(clock) ~= "function" then
    error("OfflineEnergy clock 必须是函数")
  end
  local sessionKey = requireSession(store, session)
  local clockFn = clock or os.time
  local energy = {handlers = {}}

  local function nowSeconds()
    local now = clockFn()
    if type(now) ~= "number" or now ~= now then
      error("clock 必须返回秒数：" .. tostring(now))
    end
    return math.floor(now)
  end

  local function settle(requestName, head, mutator)
    local key = "energy:" .. requestName .. ":" .. sessionKey .. ":" .. requireSequence(head)
    local _, result = store.settle_once(key, mutator)
    return result
  end

  -- Compose inventory changes with recovery on the caller's transaction copy.
  -- This never loads or saves a second profile or creates a nested receipt.
  function energy.add_in_profile(profile, amount, timestamp)
    assert(type(amount) == "number" and math.tointeger(amount) and amount > 0, "体力增量无效")
    local now = timestamp or nowSeconds()
    settleDailyReset(profile, now)
    settleRecovery(profile, now)
    local balance = energyCount(profile)
    assert(amount <= overflowLimit() - balance, "体力超溢出上限")
    return addEnergy(profile, amount)
  end

  function energy.sync_time()
    local profile = store.load()
    if type(profile) ~= "table" then
      error("没有可同步体力的存档")
    end
    local now = nowSeconds()
    local dayChanged = settleDailyReset(profile, now)
    local count, limit, changed = settleRecovery(profile, now)
    if changed or dayChanged then
      store.save(profile)
    end
    return buildInfo(profile, count, limit)
  end

  energy.handlers.GetEnergyRecoverInfoReq = function(_msg, _head)
    return {info = energy.sync_time()}
  end

  energy.handlers.BuyCountResourceReq = function(msg, head)
    if type(msg) ~= "table" then
      error("购买请求为空")
    end
    if msg.timesType ~= ENERGY_TIMES_TYPE then
      error("不支持的购买类型 timesType：" .. tostring(msg.timesType))
    end
    if type(msg.count) ~= "number" or msg.count % 1 ~= 0 or msg.count < 1 then
      error("购买数量非法：" .. tostring(msg.count))
    end
    local count = msg.count
    return settle("BuyCountResourceReq", head, function(profile)
      local now = nowSeconds()
      settleDailyReset(profile, now)
      settleRecovery(profile, now)
      local times = currentBuyTimes(profile)
      local maxTimes = maxBuyTimes()
      if times + count > maxTimes then
        error("购买次数超上限：" .. tostring(times) .. "+" .. tostring(count) .. ">" .. tostring(maxTimes))
      end
      local costs = {}
      local reward = 0
      for index = 1, count do
        local rowCosts, rowReward = buyCostAndReward(buyRowFor(times + index))
        for itemId, amount in pairs(rowCosts) do
          costs[itemId] = (costs[itemId] or 0) + amount
        end
        reward = reward + rowReward
      end
      local balance = energyCount(profile)
      if balance + reward > overflowLimit() then
        error("体力超溢出上限：" .. tostring(balance) .. "+" .. tostring(reward) .. ">" .. tostring(overflowLimit()))
      end
      for itemId, amount in pairs(costs) do
        if itemCountById(profile, itemId) < amount then
          error("余额不足：" .. tostring(itemId) .. " 需要 " .. tostring(amount))
        end
      end
      for itemId, amount in pairs(costs) do
        deductByItemId(profile, itemId, amount)
      end
      addEnergy(profile, reward)
      profile.energyRecover = times + count
      profile.itemsDirty = true
      return {
        timesType = ENERGY_TIMES_TYPE,
        cntResources = {[ENERGY_TIMES_TYPE] = times + count}
      }
    end)
  end

  energy.handlers.ExchangeEnergyReq = function(msg, head)
    if type(msg) ~= "table" then
      error("兑换请求为空")
    end
    if type(msg.items) ~= "table" then
      error("兑换请求缺少物品")
    end
    local totals = {}
    local order = {}
    for key, count in pairs(msg.items) do
      local uid = normalizeUid(key)
      if not uid then
        error("兑换物品 uid 非法：" .. tostring(key))
      end
      if type(count) ~= "number" or count % 1 ~= 0 or count < 1 then
        error("兑换数量非法：" .. tostring(count))
      end
      if not totals[uid] then
        table.insert(order, uid)
      end
      totals[uid] = (totals[uid] or 0) + count
    end
    if #order == 0 then
      error("兑换请求缺少物品")
    end
    table.sort(order)
    return settle("ExchangeEnergyReq", head, function(profile)
      local now = nowSeconds()
      settleDailyReset(profile, now)
      settleRecovery(profile, now)
      local total = 0
      local resolved = {}
      for _, uid in ipairs(order) do
        local item = findItemByUid(profile.items, uid)
        if not item then
          error("未知道具：" .. uid)
        end
        local want = totals[uid]
        if type(item.count) ~= "number" or item.count < want then
          error("道具数量不足：" .. uid)
        end
        total = total + exchangeRate(item.itemId) * want
        table.insert(resolved, {item = item, count = want})
      end
      local balance = energyCount(profile)
      if balance + total > overflowLimit() then
        error("体力超溢出上限：" .. tostring(balance) .. "+" .. tostring(total) .. ">" .. tostring(overflowLimit()))
      end
      for _, entry in ipairs(resolved) do
        entry.item.count = entry.item.count - entry.count
      end
      addEnergy(profile, total)
      profile.itemsDirty = true
      return {}
    end)
  end

  return energy
end

return M
