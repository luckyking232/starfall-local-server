local M = {}
local TUPLE_TYPE_ITEM = 1
local TUPLE_TYPE_CARD = 2

local function requireSequence(head)
  local sequence = type(head) == "table" and head.sequence or nil
  if sequence == nil or tostring(sequence) == "" then
    error("抽卡请求缺少 sequence，无法构造幂等键")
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
    error("抽卡会话 session 必须为正整数：" .. tostring(session))
  end
  return session
end

local function isPositiveInt32(value)
  return type(value) == "number" and value > 0 and value <= 0x7fffffff and value % 1 == 0
end

local function isReplayableTuple(item, tupleType)
  return type(item) == "table" and item.tupleType == tupleType
    and isPositiveInt32(item.itemId) and isPositiveInt32(item.count)
end

local function isDenseArray(items)
  if type(items) ~= "table" then
    return false
  end
  local length, count = #items, 0
  for index in pairs(items) do
    if not isPositiveInt32(index) or index > length then
      return false
    end
    count = count + 1
  end
  return count == length
end

local function hasReplayableChanges(changes)
  if changes == nil then
    return true
  end
  if not isDenseArray(changes) then
    return false
  end
  for _, item in ipairs(changes) do
    if not isReplayableTuple(item, TUPLE_TYPE_ITEM) or (item.uid ~= nil and math.tointeger(item.uid) == nil) then
      return false
    end
  end
  return true
end

local function isReplayableResult(result)
  if type(result) ~= "table" or result._offlineDisabledReason ~= nil or not isPositiveInt32(result.poolId) then
    return false
  end
  -- The original LotteryEffect uses this display row to choose the scene color.
  local pool = TableData.GetConfig(result.poolId, "BaseGacha", true)
  if type(pool) ~= "table" or type(pool.type) ~= "number" then
    return false
  end
  local drops = result.drops
  if not isDenseArray(drops) or #drops == 0 then
    return false
  end
  -- Validate every saved card before dispatch can notify or animate any of them.
  for _, drop in ipairs(drops) do
    local item = type(drop) == "table" and drop.item
    if not isReplayableTuple(item, TUPLE_TYPE_CARD) or item.count ~= 1 or (math.tointeger(item.uid) or 0) < 1
        or (drop.isNew ~= nil and type(drop.isNew) ~= "boolean")
        or not hasReplayableChanges(drop.changeItem) then
      return false
    end
    local card = TableData.GetConfig(item.itemId, "BaseCard", true)
    if type(card) ~= "table" or type(card.star) ~= "number" or type(card.type) ~= "number" then
      return false
    end
  end
  return true
end

function M.new(store, session)
  if type(store) ~= "table" or type(store.load) ~= "function" then
    error("OfflineGacha 需要带 load 的存档 store")
  end
  local sessionKey = requireSession(store, session)
  local gacha = {handlers = {}, invalidReceiptReason = "历史招募回执不完整，暂不能回放"}

  gacha.handlers.DoGachaReq = function(msg, head)
    local key = "gacha:DoGachaReq:" .. sessionKey .. ":" .. requireSequence(head)
    -- The slot's load returns a detached profile. Replays do not enter settlement.
    local profile = store.load()
    local transactions = profile and profile.processed_transactions
    local receipt = type(transactions) == "table" and transactions[key]
    if receipt then
      local result = type(receipt) == "table" and receipt.result
      if isReplayableResult(result) then
        return result
      end
      return {_offlineDisabledReason = gacha.invalidReceiptReason}
    end

    if type(msg) ~= "table" then
      error("抽卡请求为空")
    end
    local modeId = msg.gachaMode
    if type(modeId) ~= "number" or modeId % 1 ~= 0 then
      error("抽卡方式无效：" .. tostring(modeId))
    end
    if not TableData.GetConfig(modeId, "BaseGachaMode", true) then
      error("未知抽卡方式：" .. tostring(modeId))
    end
    return {_offlineDisabledReason = "招募出卡分配待核对，暂挂"}
  end

  gacha.handlers.GetGachaRecordsReq = function(msg, _head)
    if type(msg) ~= "table" then
      error("抽卡记录请求为空")
    end
    local poolId = msg.poolId
    if type(poolId) ~= "number" or poolId % 1 ~= 0 or poolId < 1 then
      error("抽卡记录卡池编号无效：" .. tostring(poolId))
    end
    local profile = store.load()
    local state = type(profile) == "table" and profile.gachaState or nil
    local records = type(state) == "table" and state.records or nil
    local bucket = type(records) == "table" and (records[poolId] or records[tostring(poolId)]) or nil
    return {records = bucket or {}}
  end

  return gacha
end

return M
