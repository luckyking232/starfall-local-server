-- 《星落》本地抽卡核心模块（localSimulation=true 的本地模拟池）。
--
-- 真实性边界（务必阅读）：
-- * 卡池档位由 BaseGacha.drop_pool 的星级权重与 BaseGacha.content 展示名单
--   按顺序配对构建，卡内名单即客户端公示名单；单卡具体掉率构成客户端不可证，
--   本模块不声称等同于原服务器概率，不联网、不伪造真实回包。
-- * 保底按 BaseGachaBottomPool.bottom_type 共享计数、bottom_num 硬保底；
--   软保底按 BaseGachaBottomUp.up_add 对 up_pool 档位权重递增（加在档位权重上，
--   其余档权重不变，总权重随之超过 10000）；4★ 档计数在抽出同级或更高档时重置
--   （十连至少 4★ 由此推出）。以上重置/加权细则为本地模拟规则，服务端不可证。
-- * UP 机制：main_card_ids + bottom_main/bottom_main_type；UP 掷签份额客户端
--   不可证，本地固定为 5000/10000；targetCount+1 >= bottom_main 时下一 5★ 必为
--   UP（isReach=true，对应客户端“必出5★限定探险者”文案）。
-- * 重复卡按 BaseCard.change_item 转换为碎片/道具（isNew=false）；觉醒已满
--   （grade >= grade_max）按 change_item_full 转换——与客户端 ItemTipsWindow
--   展示语义一致，具体服务端规则不可证。
-- * 所有随机选择由 profile.gachaState 的可复现种子（splitmix64）推进；注入 rng
--   仅为测试接缝。回包字段严格按真实 Proto，不编造 reachNum 等协议外字段。
-- * 只支持 profile.gachaInfo.openList 当前有效的池；已结束/未开放池拒绝抽卡并
--   在 gachaState.historyPools 另存本地历史标记，历史池后续单独入口。
local OfflineTime = require("OfflineTime")

local M = {}

M.localSimulation = true

local TUPLE_TYPE_ITEM = 1
local TUPLE_TYPE_CARD = 2
local ROLL_BASE = 10000
local UP_SHARE = 5000
local DEFAULT_RNG_SEED = 0x5EED5EED5EED5EED
local DEFAULT_NEXT_CARD_UID = 1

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

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tableName .. " 配置：" .. tostring(id))
  end
  return config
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

local function mapGet(map, id)
  if type(map) ~= "table" then
    return nil
  end
  local value = map[id]
  if value ~= nil then
    return value
  end
  return map[tostring(id)]
end

local function mapHasId(map, id)
  return mapGet(map, id) ~= nil
end

local function itemBalance(items, itemId)
  local total = 0
  for _, item in ipairs(items or {}) do
    if type(item) == "table" and item.itemId == itemId then
      total = total + (item.count or 0)
    end
  end
  return total
end

local function deductItem(items, itemId, amount)
  local remaining = amount
  for _, item in ipairs(items or {}) do
    if remaining <= 0 then
      break
    end
    if type(item) == "table" and item.itemId == itemId then
      local take = math.min(item.count or 0, remaining)
      item.count = (item.count or 0) - take
      remaining = remaining - take
    end
  end
end

local function allocateItemUid(profile)
  local integer = math.tointeger(profile.nextItemUid or 100000)
  if not integer then
    error("存档 nextItemUid 无效：" .. tostring(profile.nextItemUid))
  end
  local used = {}
  for _, item in ipairs(profile.items or {}) do
    local uid = normalizeUid(type(item) == "table" and item.itemUid or nil)
    if uid then
      used[uid] = true
    end
  end
  repeat
    integer = integer + 1
  until not used[string.format("%d", integer)]
  profile.nextItemUid = integer
  return integer
end

local function grantItem(profile, itemId, count)
  for _, item in ipairs(profile.items or {}) do
    if type(item) == "table" and item.itemId == itemId then
      item.count = (item.count or 0) + count
      return item
    end
  end
  profile.items = profile.items or {}
  local item = {
    itemUid = allocateItemUid(profile),
    uin = profile.actor.uin,
    itemId = itemId,
    count = count,
    expireStamp = 0
  }
  table.insert(profile.items, item)
  return item
end

local function allocateCardUid(profile)
  local used = {}
  local maxUid = 0
  for _, card in ipairs(profile.cardList or {}) do
    local uid = normalizeUid(type(card) == "table" and card.cardUid or nil)
    if uid then
      used[uid] = true
      local integer = math.tointeger(tonumber(uid))
      if integer and integer > maxUid then
        maxUid = integer
      end
    end
  end
  local integer = profile.nextCardUid
  if integer == nil then
    integer = DEFAULT_NEXT_CARD_UID
  end
  integer = math.tointeger(integer)
  if not integer or integer < 1 then
    error("存档 nextCardUid 无效：" .. tostring(profile.nextCardUid))
  end
  if integer <= maxUid then
    integer = maxUid + 1
  end
  while used[string.format("%d", integer)] do
    integer = integer + 1
  end
  profile.nextCardUid = integer + 1
  return integer
end

local function findCard(profile, cardId)
  for _, card in ipairs(profile.cardList or {}) do
    if type(card) == "table" and card.cardId == cardId then
      return card
    end
  end
  return nil
end

local function parseTuple(text, label)
  if type(text) ~= "string" then
    error(label .. " 必须是 type:itemId:count 字符串：" .. tostring(text))
  end
  local tupleType, itemId, count = text:match("^(%d+):(%d+):(%d+)$")
  if not tupleType then
    error(label .. " 无法按 type:itemId:count 解析：" .. tostring(text))
  end
  tupleType = tonumber(tupleType)
  itemId = tonumber(itemId)
  count = tonumber(count)
  if itemId < 1 or count < 1 then
    error(label .. " 数值非法：" .. tostring(text))
  end
  return tupleType, itemId, count
end

-- splitmix64：Lua 5.4 整数按 2^64 回绕，>> 为逻辑移位
local function splitmix64(x)
  x = x + 0x9E3779B97F4A7C15
  local z = x
  z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
  z = (z ~ (z >> 27)) * 0x94D049BB133111EB
  return z ~ (z >> 31)
end

local function calculatorAttr(card)
  if type(CardData) ~= "table" or type(CardData.CalculatorCardAttr) ~= "function" then
    error("缺少 CardData.CalculatorCardAttr")
  end
  return CardData.CalculatorCardAttr(card, {})
end

local function parseTierList(dropPool, owner)
  if type(dropPool) ~= "table" or #dropPool < 1 then
    error("BaseGacha 缺少 drop_pool：" .. tostring(owner))
  end
  local tiers = {}
  for _, text in ipairs(dropPool) do
    local id, weight = tostring(text):match("^(%d+):(%d+)$")
    id, weight = tonumber(id), tonumber(weight)
    if not id or not weight or weight < 1 then
      error("BaseGacha.drop_pool 无法解析：" .. tostring(text))
    end
    table.insert(tiers, {poolId = id, weight = weight})
  end
  return tiers
end

-- content 结构与真实客户端 LotteryProbabilityWindow 的位置解析一致：
-- content[1] 恒为 "C,标题文本,文案1:文案2..." 标题行（第 3 段是冒号分隔的
-- 文案列表，长度任意）；第 1 档 = content[2] 档头 + content[3] 卡单 +
-- content[4] UP 标记单；第 2 档 = content[5..7] 同构；第 3 档起档头与卡单
-- 成对、无 UP 标记行。不能按行内容猜测行型——单文案的 C 行与档头同形。
local function parseContentGroups(content, owner)
  if type(content) ~= "table" then
    error("BaseGacha 缺少 content：" .. tostring(owner))
  end
  if type(content[1]) ~= "string" or content[1]:match("^C,") == nil then
    error("BaseGacha.content 缺少 C 标题行：" .. tostring(owner))
  end
  local groups = {}
  local index = 2
  local function readGroup(hasMarks)
    local header = content[index]
    if type(header) ~= "string" or header:match("^%u,%d+,%d+$") == nil then
      error("BaseGacha.content 档头无效：" .. tostring(owner) .. "（第 " .. index .. " 行）")
    end
    local cardsEntry = content[index + 1]
    if type(cardsEntry) ~= "string" then
      error("BaseGacha.content 组缺卡单：" .. tostring(owner))
    end
    local cards = {}
    for token in string.gmatch(cardsEntry, "[^:]+") do
      local cardId = tonumber(token)
      if not cardId or cardId % 1 ~= 0 then
        error("BaseGacha.content 卡号非法：" .. tostring(token))
      end
      table.insert(cards, cardId)
    end
    if #cards < 1 then
      error("BaseGacha.content 组卡单为空：" .. tostring(owner))
    end
    if hasMarks and type(content[index + 2]) ~= "string" then
      error("BaseGacha.content 组缺 UP 标记行：" .. tostring(owner))
    end
    table.insert(groups, cards)
    index = index + (hasMarks and 3 or 2)
  end
  readGroup(true)
  readGroup(true)
  while index <= #content do
    readGroup(false)
  end
  return groups
end

local function tierIndexByPoolId(tiers, poolId)
  for index, tier in ipairs(tiers) do
    if tier.poolId == poolId then
      return index
    end
  end
  return nil
end

local function parseUpAdd(upAdd, owner)
  if type(upAdd) ~= "table" then
    error("BaseGachaBottomUp 缺少 up_add：" .. tostring(owner))
  end
  local adds = {}
  for _, text in ipairs(upAdd) do
    local from, to, add = tostring(text):match("^(%d+):(%d+):(%d+)$")
    from, to, add = tonumber(from), tonumber(to), tonumber(add)
    if not from or not to or not add or from < 1 or to < from then
      error("BaseGachaBottomUp.up_add 无法解析：" .. tostring(text))
    end
    table.insert(adds, {from = from, to = to, add = add})
  end
  return adds
end

local function buildModel(poolId)
  local poolConfig = requireConfig(poolId, "BaseGacha")
  local tiers = parseTierList(poolConfig.drop_pool, poolId)
  local groups = parseContentGroups(poolConfig.content, poolId)
  if #groups ~= #tiers then
    error("BaseGacha content 组数与 drop_pool 档位数不一致：" .. tostring(poolId)
      .. "（" .. #groups .. " 组 / " .. #tiers .. " 档）")
  end
  for index, tier in ipairs(tiers) do
    tier.cards = groups[index]
    for _, cardId in ipairs(tier.cards) do
      requireConfig(cardId, "BaseCard")
    end
  end
  local bottoms = {}
  if poolConfig.bottom_pool ~= nil then
    if type(poolConfig.bottom_pool) ~= "table" then
      error("BaseGacha.bottom_pool 无效：" .. tostring(poolId))
    end
    for _, bottomId in ipairs(poolConfig.bottom_pool) do
      local row = requireConfig(bottomId, "BaseGachaBottomPool")
      if type(row.bottom_num) ~= "number" or row.bottom_num % 1 ~= 0 or row.bottom_num < 1 then
        error("BaseGachaBottomPool 缺少 bottom_num：" .. tostring(bottomId))
      end
      if type(row.bottom_type) ~= "number" or row.bottom_type % 1 ~= 0 or row.bottom_type < 1 then
        error("BaseGachaBottomPool 缺少 bottom_type：" .. tostring(bottomId))
      end
      if type(row.priority) ~= "number" then
        error("BaseGachaBottomPool 缺少 priority：" .. tostring(bottomId))
      end
      if row.bottom_time ~= nil and row.bottom_time ~= -1 then
        error("不支持的 bottom_time：" .. tostring(bottomId))
      end
      local tierIndex = tierIndexByPoolId(tiers, row.drop_pool)
      if not tierIndex then
        error("BaseGachaBottomPool 引用了外池 drop_pool：" .. tostring(bottomId))
      end
      table.insert(bottoms, {
        bottomNum = row.bottom_num,
        bottomType = row.bottom_type,
        priority = row.priority,
        tierIndex = tierIndex
      })
    end
    table.sort(bottoms, function(a, b) return a.priority < b.priority end)
    for index = 2, #bottoms do
      if bottoms[index].priority == bottoms[index - 1].priority then
        error("BaseGachaBottomPool priority 重复：" .. tostring(poolId))
      end
    end
  end
  local softUp
  if poolConfig.bottom_up ~= nil then
    local row = requireConfig(poolConfig.bottom_up, "BaseGachaBottomUp")
    local tierIndex = tierIndexByPoolId(tiers, row.up_pool)
    if not tierIndex then
      error("BaseGachaBottomUp 引用了外池 up_pool：" .. tostring(poolConfig.bottom_up))
    end
    local counterType
    for _, bottom in ipairs(bottoms) do
      if bottom.tierIndex == tierIndex then
        counterType = bottom.bottomType
        break
      end
    end
    if not counterType then
      error("BaseGachaBottomUp 找不到对应保底计数：" .. tostring(poolConfig.bottom_up))
    end
    softUp = {
      tierIndex = tierIndex,
      bottomType = counterType,
      adds = parseUpAdd(row.up_add, poolConfig.bottom_up)
    }
  end
  local up
  if poolConfig.main_card_ids ~= nil then
    if type(poolConfig.main_card_ids) ~= "table" or #poolConfig.main_card_ids < 1 then
      error("BaseGacha.main_card_ids 无效：" .. tostring(poolId))
    end
    if type(poolConfig.bottom_main) ~= "number" or poolConfig.bottom_main % 1 ~= 0
        or poolConfig.bottom_main < 1 then
      error("BaseGacha 缺少 bottom_main：" .. tostring(poolId))
    end
    if type(poolConfig.bottom_main_type) ~= "number" or poolConfig.bottom_main_type % 1 ~= 0
        or poolConfig.bottom_main_type < 1 then
      error("BaseGacha 缺少 bottom_main_type：" .. tostring(poolId))
    end
    local mainSet = {}
    for _, cardId in ipairs(poolConfig.main_card_ids) do
      if type(cardId) ~= "number" or cardId % 1 ~= 0 then
        error("BaseGacha.main_card_ids 卡号非法：" .. tostring(poolId))
      end
      if tierIndexByPoolId({tiers[1]}, cardId) == nil then
        local found = false
        for _, member in ipairs(tiers[1].cards) do
          if member == cardId then
            found = true
            break
          end
        end
        if not found then
          error("UP 卡不在顶档名单：" .. tostring(cardId) .. "（池 " .. tostring(poolId) .. "）")
        end
      end
      mainSet[cardId] = true
    end
    local nonUp = {}
    for _, cardId in ipairs(tiers[1].cards) do
      if not mainSet[cardId] then
        table.insert(nonUp, cardId)
      end
    end
    up = {
      cardIds = poolConfig.main_card_ids,
      nonUp = nonUp,
      bottomMain = poolConfig.bottom_main,
      mainType = poolConfig.bottom_main_type
    }
  end
  if type(poolConfig.gacha_mode) ~= "table" or #poolConfig.gacha_mode < 1 then
    error("BaseGacha 缺少 gacha_mode：" .. tostring(poolId))
  end
  return {
    poolId = poolId,
    config = poolConfig,
    tiers = tiers,
    bottoms = bottoms,
    display = bottoms[1],
    softUp = softUp,
    up = up
  }
end

local modelCache = {}

local function buildModelCached(poolId)
  local cached = modelCache[poolId]
  if cached == nil then
    local ok, model = pcall(buildModel, poolId)
    if ok then
      cached = model
    else
      cached = {buildError = tostring(model)}
    end
    modelCache[poolId] = cached
  end
  if cached.buildError then
    return nil, cached.buildError
  end
  return cached
end

local function requireModel(poolId)
  local model, buildError = buildModelCached(poolId)
  if not model then
    error("卡池配置无效，无法构建本地模拟池：" .. tostring(poolId)
      .. "（" .. tostring(buildError) .. "）")
  end
  return model
end

local function findPoolByMode(modeId)
  local found
  for poolId, poolConfig in pairs(TableData.GetTable("BaseGacha") or {}) do
    if type(poolConfig) == "table" and type(poolConfig.gacha_mode) == "table" then
      for _, candidate in ipairs(poolConfig.gacha_mode) do
        if candidate == modeId then
          if found then
            error("抽卡方式被多个卡池引用：" .. tostring(modeId))
          end
          found = tonumber(poolId)
        end
      end
    end
  end
  if not found then
    error("抽卡方式未关联任何卡池：" .. tostring(modeId))
  end
  return found
end

local function isOpenNow(openList, poolId, now)
  local value = mapGet(openList, poolId)
  if value == nil then
    return false
  end
  if type(value) ~= "number" then
    error("openList 结束时间无效：" .. tostring(poolId))
  end
  return value == -1 or value > now
end

local function normalizeCountMap(map, label)
  local result = {}
  if map == nil then
    return result
  end
  if type(map) ~= "table" then
    error("存档 " .. label .. " 无效")
  end
  for key, value in pairs(map) do
    local id = tonumber(key)
    if not id or id % 1 ~= 0 then
      error("存档 " .. label .. " 键无效：" .. tostring(key))
    end
    if type(value) ~= "number" or value % 1 ~= 0 or value < 0 then
      error("存档 " .. label .. " 计数无效：" .. tostring(key))
    end
    result[id] = value
  end
  return result
end

local function softUpAdd(adds, n)
  for _, row in ipairs(adds) do
    if n >= row.from and n <= row.to then
      return row.add
    end
  end
  return 0
end

local function computeIsReach(model, state)
  if not model.up then
    return false
  end
  local target = state.targetCount[model.up.mainType] or 0
  return target + 1 >= model.up.bottomMain
end

local function seedFloorsFromPoolList(poolList, floors)
  for _, entry in ipairs(poolList) do
    local poolId = tonumber(type(entry) == "table" and entry.poolId or nil)
    local floorCount = tonumber(type(entry) == "table" and entry.floorCount or nil)
    if poolId and floorCount and floorCount > 0 then
      local model = buildModelCached(poolId)
      if model and model.display then
        local bottomType = model.display.bottomType
        if (floors[bottomType] or 0) < floorCount then
          floors[bottomType] = floorCount
        end
      end
    end
  end
end

local function markHistoryPools(profile, state, now)
  local gachaInfo = profile.gachaInfo
  local function mark(poolId)
    if type(poolId) == "number" and poolId % 1 == 0
        and TableData.GetConfig(poolId, "BaseGacha")
        and not isOpenNow(gachaInfo.openList, poolId, now) then
      state.historyPools[poolId] = true
    end
  end
  for _, entry in ipairs(gachaInfo.poolList) do
    mark(tonumber(type(entry) == "table" and entry.poolId or nil))
  end
  for key in pairs(gachaInfo.openList) do
    mark(tonumber(key))
  end
end

local function ensureState(profile, now)
  local gachaInfo = profile.gachaInfo
  if type(gachaInfo) ~= "table" then
    gachaInfo = {}
    profile.gachaInfo = gachaInfo
  end
  if type(gachaInfo.openList) ~= "table" then
    gachaInfo.openList = {}
  end
  if type(gachaInfo.poolList) ~= "table" then
    gachaInfo.poolList = {}
  end
  gachaInfo.dailyGachaCount = normalizeCountMap(gachaInfo.dailyGachaCount, "dailyGachaCount")
  gachaInfo.totalGachaCount = normalizeCountMap(gachaInfo.totalGachaCount, "totalGachaCount")
  gachaInfo.dailyFreeCount = normalizeCountMap(gachaInfo.dailyFreeCount, "dailyFreeCount")
  local state = profile.gachaState
  if type(state) ~= "table" then
    state = {}
    profile.gachaState = state
  end
  state.localSimulation = true
  if state.rngSeed == nil then
    state.rngSeed = DEFAULT_RNG_SEED
  end
  if type(state.rngSeed) ~= "number" or state.rngSeed % 1 ~= 0 then
    error("存档 gachaState.rngSeed 无效：" .. tostring(state.rngSeed))
  end
  if state.rngCounter == nil then
    state.rngCounter = 0
  end
  if type(state.rngCounter) ~= "number" or state.rngCounter % 1 ~= 0 or state.rngCounter < 0 then
    error("存档 gachaState.rngCounter 无效：" .. tostring(state.rngCounter))
  end
  if type(state.floors) ~= "table" then
    state.floors = {}
  end
  if type(state.targetCount) ~= "table" then
    state.targetCount = {}
  end
  if type(state.records) ~= "table" then
    state.records = {}
  end
  if type(state.recordIndex) ~= "table" then
    state.recordIndex = {}
  end
  if state.recordSeq == nil then
    state.recordSeq = 0
  end
  if type(state.recordSeq) ~= "number" or state.recordSeq % 1 ~= 0 or state.recordSeq < 0 then
    error("存档 gachaState.recordSeq 无效：" .. tostring(state.recordSeq))
  end
  if type(state.historyPools) ~= "table" then
    state.historyPools = {}
  end
  if state.floorsSeeded ~= true then
    seedFloorsFromPoolList(gachaInfo.poolList, state.floors)
    state.floorsSeeded = true
  end
  local today = OfflineTime.day_key(now)
  if state.dailyDay == nil then
    state.dailyDay = today
  elseif state.dailyDay ~= today then
    gachaInfo.dailyGachaCount = {}
    gachaInfo.dailyFreeCount = {}
    state.dailyDay = today
  end
  markHistoryPools(profile, state, now)
  return state
end

local function parseCostList(cost, owner)
  if cost == nil then
    error("BaseGachaMode 缺少 cost：" .. tostring(owner))
  end
  if type(cost) ~= "table" then
    error("BaseGachaMode.cost 无效：" .. tostring(owner))
  end
  local result = {}
  for _, text in ipairs(cost) do
    local tupleType, itemId, count = parseTuple(text, "BaseGachaMode.cost")
    if tupleType ~= TUPLE_TYPE_ITEM then
      error("不支持的抽卡消耗类型：" .. tostring(tupleType) .. "（" .. tostring(owner) .. "）")
    end
    requireConfig(itemId, "BaseItem")
    table.insert(result, {itemId = itemId, count = count})
  end
  return result
end

local function parseCostChange(costChange, owner)
  local rules = {}
  if costChange == nil then
    return rules
  end
  if type(costChange) ~= "table" then
    error("BaseGachaMode.cost_change 无效：" .. tostring(owner))
  end
  for _, text in ipairs(costChange) do
    local fromId, toId, per = tostring(text):match("^(%d+):(%d+):(%d+)$")
    fromId, toId, per = tonumber(fromId), tonumber(toId), tonumber(per)
    if not fromId or not toId or not per or per < 1 then
      error("BaseGachaMode.cost_change 无法解析：" .. tostring(text))
    end
    requireConfig(toId, "BaseItem")
    rules[fromId] = {toId = toId, per = per}
  end
  return rules
end

local function planCost(profile, gachaInfo, modeConfig, modeId)
  local freeCount = gachaInfo.dailyFreeCount[modeId] or 0
  if freeCount > 0 then
    return {free = true, deductions = {}}
  end
  local costs = parseCostList(modeConfig.cost, modeId)
  local rules = parseCostChange(modeConfig.cost_change, modeId)
  local deductions = {}
  local function add(itemId, count)
    if count > 0 then
      for _, entry in ipairs(deductions) do
        if entry.itemId == itemId then
          entry.count = entry.count + count
          return
        end
      end
      table.insert(deductions, {itemId = itemId, count = count})
    end
  end
  for _, cost in ipairs(costs) do
    local balance = itemBalance(profile.items, cost.itemId)
    if balance >= cost.count then
      add(cost.itemId, cost.count)
    else
      local rule = rules[cost.itemId]
      if not rule then
        error("抽卡道具不足：" .. tostring(cost.itemId) .. "（无绑定钻石补齐配置）")
      end
      local missing = cost.count - balance
      local substitute = missing * rule.per
      if itemBalance(profile.items, rule.toId) < substitute then
        error("抽卡道具不足：" .. tostring(cost.itemId) .. " 缺 " .. missing
          .. "，补齐需 " .. tostring(rule.toId) .. "×" .. substitute)
      end
      add(cost.itemId, balance)
      add(rule.toId, substitute)
    end
  end
  return {free = false, deductions = deductions}
end

local function performDraw(state, model, rng)
  local forcedTier
  for _, bottom in ipairs(model.bottoms) do
    local count = state.floors[bottom.bottomType] or 0
    if count + 1 >= bottom.bottomNum then
      forcedTier = bottom.tierIndex
      break
    end
  end
  local tierIndex
  if forcedTier then
    tierIndex = forcedTier
  else
    local total = 0
    local weights = {}
    for index, tier in ipairs(model.tiers) do
      local weight = tier.weight
      if model.softUp and model.softUp.tierIndex == index then
        local count = state.floors[model.softUp.bottomType] or 0
        weight = weight + softUpAdd(model.softUp.adds, count + 1)
      end
      weights[index] = weight
      total = total + weight
    end
    local roll = rng(total)
    local cumulative = 0
    for index = 1, #model.tiers do
      cumulative = cumulative + weights[index]
      if roll <= cumulative then
        tierIndex = index
        break
      end
    end
  end
  local tier = model.tiers[tierIndex]
  local cardId
  if tierIndex == 1 and model.up then
    local mainType = model.up.mainType
    local target = state.targetCount[mainType] or 0
    local win
    if target + 1 >= model.up.bottomMain or #model.up.nonUp == 0 then
      win = true
    else
      win = rng(ROLL_BASE) <= UP_SHARE
    end
    if win then
      cardId = model.up.cardIds[rng(#model.up.cardIds)]
      state.targetCount[mainType] = 0
    else
      cardId = model.up.nonUp[rng(#model.up.nonUp)]
      state.targetCount[mainType] = target + 1
    end
  else
    cardId = tier.cards[rng(#tier.cards)]
  end
  for _, bottom in ipairs(model.bottoms) do
    if tierIndex <= bottom.tierIndex then
      state.floors[bottom.bottomType] = 0
    else
      state.floors[bottom.bottomType] = (state.floors[bottom.bottomType] or 0) + 1
    end
  end
  return cardId
end

local function createCard(profile, cardId, now)
  local cardConfig = requireConfig(cardId, "BaseCard")
  for _, field in ipairs({"level", "quality", "grade", "star", "fashion_id"}) do
    if type(cardConfig[field]) ~= "number" then
      error("BaseCard 缺少字段 " .. field .. "：" .. tostring(cardId))
    end
  end
  local skill2Level = {}
  for _, key in ipairs({"normal_skill", "special_skill", "burst_skill"}) do
    local skillId = cardConfig[key]
    if type(skillId) == "number" and skillId > 0 then
      skill2Level[skillId] = 1
    end
  end
  profile.cardList = profile.cardList or {}
  local card = {
    cardUid = allocateCardUid(profile),
    uin = profile.actor.uin,
    cardId = cardId,
    level = cardConfig.level,
    quality = cardConfig.quality,
    grade = cardConfig.grade,
    exp = 0,
    power = 0,
    skill2Level = skill2Level,
    gradeUpSkills = {},
    attributes = {},
    fashionId = cardConfig.fashion_id,
    ownFashionIds = {[cardConfig.fashion_id] = now},
    wearBadgeUids = {},
    badgeSuitIds = {},
    badgeAttributes = {},
    badgeId2Levels = {},
    focus = false,
    handBookReward = false
  }
  card.attributes = calculatorAttr(clone(card))
  local total = 0
  for attrId, value in pairs(card.attributes) do
    local row = requireConfig(attrId, "BaseAttribute")
    if type(row.power) ~= "number" then
      error("BaseAttribute 缺少战力权重：" .. tostring(attrId))
    end
    total = total + value * row.power
  end
  card.power = math.floor(total / 10000)
  table.insert(profile.cardList, card)
  profile.cardSyncKey = (profile.cardSyncKey or 0) + 1
  profile.cardsDirty = true
  profile.ownFashions = profile.ownFashions or {}
  if not mapHasId(profile.ownFashions, cardConfig.fashion_id) then
    profile.ownFashions[cardConfig.fashion_id] = now
    profile.fashionDirty = true
  end
  return card
end

local function grantDrop(profile, cardId, now)
  local existing = findCard(profile, cardId)
  if existing then
    local cardConfig = requireConfig(cardId, "BaseCard")
    local grade = existing.grade or 0
    local source
    if type(cardConfig.grade_max) == "number" and grade >= cardConfig.grade_max then
      source = cardConfig.change_item_full
    else
      source = cardConfig.change_item
    end
    if type(source) ~= "table" then
      error("BaseCard 缺少重复转换配置：" .. tostring(cardId))
    end
    local changeItems = {}
    for _, text in ipairs(source) do
      local tupleType, itemId, count = parseTuple(text, "BaseCard 转换")
      if tupleType ~= TUPLE_TYPE_ITEM then
        error("重复卡转换仅支持普通物品：" .. tostring(text))
      end
      requireConfig(itemId, "BaseItem")
      local stack = grantItem(profile, itemId, count)
      table.insert(changeItems, {
        tupleType = TUPLE_TYPE_ITEM,
        itemId = itemId,
        count = count,
        uid = stack.itemUid
      })
    end
    profile.itemsDirty = true
    return {
      tuple = {tupleType = TUPLE_TYPE_CARD, itemId = cardId, count = 1, uid = existing.cardUid},
      changeItem = changeItems,
      isNew = false
    }
  end
  local card = createCard(profile, cardId, now)
  return {
    tuple = {tupleType = TUPLE_TYPE_CARD, itemId = cardId, count = 1, uid = card.cardUid},
    changeItem = {},
    isNew = true
  }
end

local function appendRecord(state, recordKey, poolId, tuple, now, uin)
  local bucket = state.records[recordKey]
  if not bucket then
    bucket = {}
    state.records[recordKey] = bucket
  end
  local index = (state.recordIndex[recordKey] or 0) + 1
  state.recordIndex[recordKey] = index
  state.recordSeq = state.recordSeq + 1
  table.insert(bucket, {
    poolId = poolId,
    gachaDrop = {clone(tuple)},
    timestamp = now,
    uin = uin,
    index = index,
    recordId = state.recordSeq
  })
end

local function sharesCounter(model, affected)
  for _, bottom in ipairs(model.bottoms) do
    if affected[bottom.bottomType] then
      return true
    end
  end
  return false
end

local function applyFloorToEntry(entry, model, state)
  if model.display then
    entry.floorMax = model.display.bottomNum
    entry.floorCount = state.floors[model.display.bottomType] or 0
  end
  entry.isReach = computeIsReach(model, state)
end

local function updatePoolShows(profile, state, drawnModel, now)
  local gachaInfo = profile.gachaInfo
  local affected = {}
  for _, bottom in ipairs(drawnModel.bottoms) do
    affected[bottom.bottomType] = true
  end
  local updated = {}
  local drawnSeen = false
  for _, entry in ipairs(gachaInfo.poolList) do
    local poolId = tonumber(type(entry) == "table" and entry.poolId or nil)
    if poolId then
      local model = buildModelCached(poolId)
      if model and sharesCounter(model, affected) then
        applyFloorToEntry(entry, model, state)
        if poolId == drawnModel.poolId then
          drawnSeen = true
        end
        if isOpenNow(gachaInfo.openList, poolId, now) then
          table.insert(updated, entry)
        end
      end
    end
  end
  if not drawnSeen then
    local entry
    for _, candidate in ipairs(gachaInfo.poolList) do
      if tonumber(candidate.poolId) == drawnModel.poolId then
        entry = candidate
        break
      end
    end
    if not entry then
      entry = {poolId = drawnModel.poolId, exchangeList = {}}
      table.insert(gachaInfo.poolList, entry)
    end
    applyFloorToEntry(entry, drawnModel, state)
    table.insert(updated, entry)
  end
  table.sort(updated, function(a, b) return tonumber(a.poolId) < tonumber(b.poolId) end)
  local result = {}
  for _, entry in ipairs(updated) do
    table.insert(result, clone(entry))
  end
  return result
end

function M.new(store, session, rng, clock)
  if type(store) ~= "table" or type(store.settle_once) ~= "function" then
    error("OfflineGacha 需要带 settle_once 的存档 store")
  end
  if rng ~= nil and type(rng) ~= "function" then
    error("OfflineGacha rng 必须是函数：" .. tostring(rng))
  end
  if clock ~= nil and type(clock) ~= "function" then
    error("OfflineGacha clock 必须是函数：" .. tostring(clock))
  end
  local sessionKey = requireSession(store, session)
  local clockFn = clock or os.time
  local gacha = {handlers = {}, localSimulation = true}

  local function nowSeconds()
    local now = clockFn()
    if type(now) ~= "number" or now ~= now then
      error("clock 必须返回秒数：" .. tostring(now))
    end
    return math.floor(now)
  end

  local function settle(requestName, head, mutator)
    local key = "gacha:" .. requestName .. ":" .. sessionKey .. ":" .. requireSequence(head)
    local _, result = store.settle_once(key, mutator)
    return result
  end

  local function makeRng(state)
    if rng then
      return function(n)
        local value = rng(n)
        if type(value) ~= "number" or value % 1 ~= 0 or value < 1 or value > n then
          error("注入 rng 返回非法值：" .. tostring(value) .. "（上限 " .. tostring(n) .. "）")
        end
        return value
      end
    end
    return function(n)
      state.rngCounter = state.rngCounter + 1
      local z = splitmix64(state.rngSeed + state.rngCounter)
      return (z % n) + 1
    end
  end

  gacha.handlers.DoGachaReq = function(msg, head)
    if type(msg) ~= "table" then
      error("抽卡请求为空")
    end
    if type(msg.gachaMode) ~= "number" or msg.gachaMode % 1 ~= 0 then
      error("抽卡方式无效：" .. tostring(msg.gachaMode))
    end
    local modeId = msg.gachaMode
    local modeConfig = TableData.GetConfig(modeId, "BaseGachaMode")
    if not modeConfig then
      error("未知抽卡方式：" .. tostring(modeId))
    end
    if type(modeConfig.gacha_time) ~= "number" or modeConfig.gacha_time % 1 ~= 0
        or modeConfig.gacha_time < 1 then
      error("BaseGachaMode 缺少 gacha_time：" .. tostring(modeId))
    end
    if type(modeConfig.day_limit_num) ~= "number" or modeConfig.day_limit_num % 1 ~= 0 then
      error("BaseGachaMode 缺少 day_limit_num：" .. tostring(modeId))
    end
    if type(modeConfig.max_num) ~= "number" or modeConfig.max_num % 1 ~= 0 then
      error("BaseGachaMode 缺少 max_num：" .. tostring(modeId))
    end
    local poolId = findPoolByMode(modeId)
    local model = requireModel(poolId)
    return settle("DoGachaReq", head, function(profile)
      local now = nowSeconds()
      local state = ensureState(profile, now)
      local gachaInfo = profile.gachaInfo
      local openValue = mapGet(gachaInfo.openList, poolId)
      if openValue == nil then
        error("卡池未开放：" .. tostring(poolId))
      end
      if type(openValue) ~= "number" then
        error("openList 结束时间无效：" .. tostring(poolId))
      end
      if openValue ~= -1 and openValue <= now then
        error("卡池已结束：" .. tostring(poolId))
      end
      local daily = gachaInfo.dailyGachaCount[modeId] or 0
      if modeConfig.day_limit_num ~= -1 and daily + 1 > modeConfig.day_limit_num then
        error("超过每日抽卡次数上限：" .. tostring(modeId))
      end
      local total = gachaInfo.totalGachaCount[modeId] or 0
      if modeConfig.max_num ~= -1 and total + 1 > modeConfig.max_num then
        error("超过抽卡次数上限：" .. tostring(modeId))
      end
      local plan = planCost(profile, gachaInfo, modeConfig, modeId)
      for _, deduction in ipairs(plan.deductions) do
        deductItem(profile.items, deduction.itemId, deduction.count)
      end
      if #plan.deductions > 0 then
        profile.itemsDirty = true
      end
      local drawRng = makeRng(state)
      local recordKey = model.config.bottom_main_type or poolId
      local drops = {}
      for _ = 1, modeConfig.gacha_time do
        local cardId = performDraw(state, model, drawRng)
        local grant = grantDrop(profile, cardId, now)
        appendRecord(state, recordKey, poolId, grant.tuple, now, profile.actor.uin)
        table.insert(drops, {
          item = grant.tuple,
          changeItem = grant.changeItem,
          isNew = grant.isNew
        })
      end
      gachaInfo.dailyGachaCount[modeId] = daily + 1
      gachaInfo.totalGachaCount[modeId] = total + 1
      if plan.free then
        gachaInfo.dailyFreeCount[modeId] = (gachaInfo.dailyFreeCount[modeId] or 0) - 1
      end
      local poolInfo = updatePoolShows(profile, state, model, now)
      profile.gachaDirty = true
      return {
        drops = drops,
        poolInfo = poolInfo,
        dailyGachaCount = clone(gachaInfo.dailyGachaCount),
        totalGachaCount = clone(gachaInfo.totalGachaCount),
        openList = clone(gachaInfo.openList),
        dailyFreeCount = clone(gachaInfo.dailyFreeCount),
        poolId = poolId
      }
    end)
  end

  gacha.handlers.GetGachaRecordsReq = function(msg, _head)
    if type(msg) ~= "table" then
      error("抽卡记录请求为空")
    end
    if type(msg.poolId) ~= "number" or msg.poolId % 1 ~= 0 or msg.poolId < 1 then
      error("抽卡记录卡池编号无效：" .. tostring(msg.poolId))
    end
    local profile = store.load()
    local state = type(profile) == "table" and profile.gachaState or nil
    local records = type(state) == "table" and state.records or nil
    local bucket = type(records) == "table" and mapGet(records, msg.poolId) or nil
    return {records = clone(bucket or {})}
  end

  return gacha
end

return M
