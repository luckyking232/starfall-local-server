local M = {}

local LEVEL_UP_ITEM_CONFIG = 70010006
local CARD_BASE_LEVEL = 1
local CARD_BASE_POWER = 6
local CARD_BASE_EXP = 7
local CARD_BASE_FASHION = 8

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
    error("成长请求缺少 sequence，无法构造幂等键")
  end
  return tostring(sequence)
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

local function gameCoinId()
  if type(COMMON_ITEM_ID) ~= "table" or type(COMMON_ITEM_ID.GAME_COIN) ~= "number" then
    error("缺少 COMMON_ITEM_ID.GAME_COIN 定义")
  end
  return COMMON_ITEM_ID.GAME_COIN
end

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tableName .. " 配置：" .. tostring(id))
  end
  return config
end

local function findCard(profile, cardId)
  for _, card in ipairs(profile.cardList or {}) do
    if type(card) == "table" and card.cardId == cardId then
      return card
    end
  end
  return nil
end

local function findItemByUid(items, uid)
  for _, item in ipairs(items or {}) do
    if type(item) == "table" and normalizeUid(item.itemUid) == uid then
      return item
    end
  end
  return nil
end

local function coinBalance(items, coinId)
  local total = 0
  for _, item in ipairs(items or {}) do
    if type(item) == "table" and item.itemId == coinId then
      total = total + (item.count or 0)
    end
  end
  return total
end

local function deductCoin(items, coinId, amount)
  local remaining = amount
  for _, item in ipairs(items or {}) do
    if remaining <= 0 then
      break
    end
    if type(item) == "table" and item.itemId == coinId then
      local take = math.min(item.count or 0, remaining)
      item.count = (item.count or 0) - take
      remaining = remaining - take
    end
  end
end

local function expItemEffects()
  local fixed = requireConfig(LEVEL_UP_ITEM_CONFIG, "BaseFixed")
  if type(fixed.array_value) ~= "string" then
    error("BaseFixed 缺少 array_value：" .. LEVEL_UP_ITEM_CONFIG)
  end
  local coinId = gameCoinId()
  local effects = {}
  for token in string.gmatch(fixed.array_value, "[^|]+") do
    local itemId = tonumber(token)
    if itemId and itemId ~= coinId then
      local itemConfig = TableData.GetConfig(itemId, "BaseItem")
      local per = itemConfig and tonumber(itemConfig.effect_value) or nil
      if per and per > 0 then
        effects[itemId] = per
      end
    end
  end
  return effects
end

local function calculatorAttr(card)
  if type(CardData) ~= "table" or type(CardData.CalculatorCardAttr) ~= "function" then
    error("缺少 CardData.CalculatorCardAttr")
  end
  return CardData.CalculatorCardAttr(card, {})
end

local function computePower(card)
  local attributes = calculatorAttr(clone(card))
  local total = 0
  for attrId, value in pairs(attributes) do
    local row = requireConfig(attrId, "BaseAttribute")
    if type(row.power) ~= "number" then
      error("BaseAttribute 缺少战力权重：" .. tostring(attrId))
    end
    total = total + value * row.power
  end
  return math.floor(total / 10000)
end

local function applyLevelUp(profile, cardId, itemUid2Count)
  local card = findCard(profile, cardId)
  if not card then
    error("卡牌不存在：" .. tostring(cardId))
  end
  local cardConfig = requireConfig(cardId, "BaseCard")
  if type(cardConfig.grow_model_id) ~= "number"
      or type(cardConfig.grow_cost_model_id) ~= "number"
      or type(cardConfig.quality_max) ~= "number" then
    error("BaseCard 配置缺少成长字段：" .. tostring(cardId))
  end
  local level = card.level
  if type(level) ~= "number" or level % 1 ~= 0 or level < 1 then
    error("卡牌等级无效：" .. tostring(level))
  end
  local quality = card.quality or 0
  local maxQualityConfig = requireConfig(cardId * 1000 + cardConfig.quality_max, "BaseCardQualityUp")
  if type(maxQualityConfig.card_level_max) ~= "number" then
    error("BaseCardQualityUp 缺少 card_level_max：" .. tostring(cardId * 1000 + cardConfig.quality_max))
  end
  if level >= maxQualityConfig.card_level_max then
    error("卡牌已满级：" .. tostring(cardId))
  end
  local levelUpConfig = requireConfig(cardConfig.grow_model_id * 1000 + level, "BaseCardLevelUp")
  if type(levelUpConfig.level_show) ~= "number" then
    error("BaseCardLevelUp 缺少 level_show：" .. tostring(cardConfig.grow_model_id * 1000 + level))
  end
  local qualityConfig = requireConfig(cardId * 1000 + quality, "BaseCardQualityUp")
  if type(qualityConfig.card_level_max_show) ~= "number" then
    error("BaseCardQualityUp 缺少 card_level_max_show：" .. tostring(cardId * 1000 + quality))
  end
  if levelUpConfig.level_show >= qualityConfig.card_level_max_show then
    error("卡牌等级已达当前突破上限：" .. tostring(cardId))
  end
  local costConfig = requireConfig(cardConfig.grow_cost_model_id * 1000 + level, "BaseCardLevelUpCost")
  if type(costConfig.next_exp) ~= "number" or type(costConfig.cost_money) ~= "number" then
    error("BaseCardLevelUpCost 缺少数值：" .. tostring(cardConfig.grow_cost_model_id * 1000 + level))
  end
  local entries = {}
  for key, count in pairs(itemUid2Count) do
    local uid = normalizeUid(key)
    if not uid then
      error("消耗物品 uid 非法：" .. tostring(key))
    end
    table.insert(entries, {uid = uid, count = count})
  end
  if #entries ~= 1 then
    error("升级请求必须恰好选择一种经验道具")
  end
  local entry = entries[1]
  if type(entry.count) ~= "number" or entry.count % 1 ~= 0 or entry.count < 1 then
    error("消耗数量非法：" .. tostring(entry.count))
  end
  local item = findItemByUid(profile.items, entry.uid)
  if not item then
    error("未知道具：" .. entry.uid)
  end
  local per = expItemEffects()[item.itemId]
  if not per then
    error("道具不能用于卡牌升级：" .. tostring(item.itemId))
  end
  local exp = card.exp or 0
  if type(exp) ~= "number" then
    error("卡牌经验无效：" .. tostring(card.exp))
  end
  local need = costConfig.next_exp - exp
  if need <= 0 then
    error("卡牌经验状态异常：" .. tostring(cardId))
  end
  local required = math.ceil(need / per)
  if entry.count ~= required then
    error("消耗数量与升级所需不符：需要 " .. required .. "，实发 " .. entry.count)
  end
  if type(item.count) ~= "number" or item.count < entry.count then
    error("材料不足：" .. tostring(item.itemId))
  end
  local coinId = gameCoinId()
  local money = entry.count * costConfig.cost_money
  if coinBalance(profile.items, coinId) < money then
    error("金币不足：" .. tostring(money))
  end
  item.count = item.count - entry.count
  deductCoin(profile.items, coinId, money)
  card.level = level + 1
  card.exp = exp + entry.count * per - costConfig.next_exp
  local noBadge = clone(card)
  noBadge.badgeAttributes = nil
  local attributes = calculatorAttr(noBadge)
  local power = computePower(card)
  card.attributes = clone(attributes)
  card.power = power
  profile.cardsDirty = true
  profile.itemsDirty = true
  profile.cardSyncKey = (profile.cardSyncKey or 0) + 1
  return {
    updateInfo = {
      cardId = cardId,
      basic = {
        [CARD_BASE_LEVEL] = card.level,
        [CARD_BASE_EXP] = card.exp,
        [CARD_BASE_POWER] = power
      },
      attributes = clone(attributes),
      syncKey = profile.cardSyncKey
    }
  }
end

local function mapHasId(map, id)
  if type(map) ~= "table" then
    return false
  end
  if map[id] then
    return true
  end
  if map[tostring(id)] then
    return true
  end
  return false
end

local function applyFashion(profile, cardId, fashionId)
  local card = findCard(profile, cardId)
  if not card then
    error("卡牌不存在：" .. tostring(cardId))
  end
  local cardConfig = requireConfig(cardId, "BaseCard")
  local fashionConfig = requireConfig(fashionId, "BaseFashion")
  if fashionConfig.card_id ~= nil and fashionConfig.card_id ~= cardId then
    error("时装不属于该卡牌：" .. tostring(fashionId) .. "（card_id=" .. tostring(fashionConfig.card_id) .. "）")
  end
  local owned = cardConfig.fashion_id == fashionId
    or mapHasId(profile.ownFashions, fashionId)
    or mapHasId(card.ownFashionIds, fashionId)
  if not owned then
    error("未拥有时装：" .. tostring(fashionId))
  end
  card.fashionId = fashionId
  local power = computePower(card)
  card.power = power
  profile.cardsDirty = true
  profile.cardSyncKey = (profile.cardSyncKey or 0) + 1
  return {
    updateInfo = {
      cardId = cardId,
      basic = {
        [CARD_BASE_FASHION] = fashionId,
        [CARD_BASE_POWER] = power
      },
      syncKey = profile.cardSyncKey
    }
  }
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
    error("成长会话 session 必须为正整数：" .. tostring(session))
  end
  return session
end

function M.new(store, session)
  if type(store) ~= "table" or type(store.settle_once) ~= "function" then
    error("OfflineGrowth 需要带 settle_once 的存档 store")
  end
  local sessionKey = requireSession(store, session)
  local growth = {handlers = {}}

  local function settle(requestName, head, mutator)
    local key = "growth:" .. requestName .. ":" .. sessionKey .. ":" .. requireSequence(head)
    local _, result = store.settle_once(key, mutator)
    return result
  end

  growth.handlers.LevelupCardReq = function(msg, head)
    if type(msg) ~= "table" then
      error("升级请求为空")
    end
    if type(msg.cardId) ~= "number" or msg.cardId % 1 ~= 0 then
      error("卡牌编号无效：" .. tostring(msg.cardId))
    end
    if type(msg.itemUid2Count) ~= "table" then
      error("升级请求缺少消耗物品")
    end
    local cardId = msg.cardId
    local spends = msg.itemUid2Count
    return settle("LevelupCardReq", head, function(profile)
      return applyLevelUp(profile, cardId, spends)
    end)
  end

  growth.handlers.ChangeCardFashionReq = function(msg, head)
    if type(msg) ~= "table" then
      error("时装请求为空")
    end
    if type(msg.cardId) ~= "number" or msg.cardId % 1 ~= 0 then
      error("卡牌编号无效：" .. tostring(msg.cardId))
    end
    if type(msg.fashionId) ~= "number" or msg.fashionId % 1 ~= 0 then
      error("时装编号无效：" .. tostring(msg.fashionId))
    end
    local cardId = msg.cardId
    local fashionId = msg.fashionId
    return settle("ChangeCardFashionReq", head, function(profile)
      return applyFashion(profile, cardId, fashionId)
    end)
  end

  return growth
end

return M
