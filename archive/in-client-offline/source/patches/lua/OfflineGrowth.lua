local M = {}

local LEVEL_UP_ITEM_CONFIG = 70010006
local CARD_BASE_LEVEL = 1
local CARD_BASE_QUALITY = 2
local CARD_BASE_GRADE = 5
local CARD_BASE_POWER = 6
local CARD_BASE_EXP = 7
local CARD_BASE_FASHION = 8
local UNIVERSAL_CARD_ITEM_TYPE = 103
local SAME_NAME_CARD_ITEM_TYPE = 104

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

local function totalCountByItemId(items, itemId)
  local total = 0
  for _, item in ipairs(items or {}) do
    if type(item) == "table" and item.itemId == itemId then
      total = total + (item.count or 0)
    end
  end
  return total
end

local function deductByItemId(items, itemId, amount)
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

local function parseCostList(cost, owner)
  if cost == nil then
    return nil
  end
  if type(cost) ~= "table" then
    error("消耗配置无效：" .. tostring(owner))
  end
  local result = {}
  for _, text in ipairs(cost) do
    local itemId, count
    if type(text) == "string" then
      local _, id, cnt = text:match("^(%d+):(%d+):(%d+)$")
      itemId, count = tonumber(id), tonumber(cnt)
    end
    if not itemId or not count then
      error("消耗配置无法解析：" .. tostring(text))
    end
    table.insert(result, {itemId = itemId, count = count})
  end
  return result
end

local function deductCosts(profile, costs, label)
  for _, cost in ipairs(costs) do
    if totalCountByItemId(profile.items, cost.itemId) < cost.count then
      error(label .. "不足：" .. tostring(cost.itemId))
    end
  end
  for _, cost in ipairs(costs) do
    deductByItemId(profile.items, cost.itemId, cost.count)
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

local function recalcAttributes(card)
  local noBadge = clone(card)
  noBadge.badgeAttributes = nil
  local attributes = calculatorAttr(noBadge)
  local power = computePower(card)
  card.attributes = clone(attributes)
  card.power = power
  return attributes, power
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
  if totalCountByItemId(profile.items, coinId) < money then
    error("金币不足：" .. tostring(money))
  end
  item.count = item.count - entry.count
  deductByItemId(profile.items, coinId, money)
  card.level = level + 1
  card.exp = exp + entry.count * per - costConfig.next_exp
  local attributes, power = recalcAttributes(card)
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

local function unlockFashionList(raw, owner)
  local result = {}
  if raw == nil then
    return result
  end
  if type(raw) == "number" then
    if raw > 0 then
      table.insert(result, raw)
    end
    return result
  end
  if type(raw) == "table" then
    for _, value in ipairs(raw) do
      if type(value) == "number" and value > 0 and value % 1 == 0 then
        table.insert(result, value)
      end
    end
    return result
  end
  error("unlock_fashion_id 配置无效：" .. tostring(owner))
end

local function grantFashion(profile, card, fashionId, stamp)
  local granted = false
  card.ownFashionIds = card.ownFashionIds or {}
  if not mapHasId(card.ownFashionIds, fashionId) then
    card.ownFashionIds[fashionId] = stamp
    granted = true
  end
  profile.ownFashions = profile.ownFashions or {}
  if not mapHasId(profile.ownFashions, fashionId) then
    profile.ownFashions[fashionId] = stamp
    granted = true
  end
  return granted
end

local function normalizedIdMap(map)
  local result = {}
  for key, value in pairs(map or {}) do
    local id = tonumber(key)
    if id then
      result[id] = value
    end
  end
  return result
end

local function applyQualityUp(profile, cardId)
  local card = findCard(profile, cardId)
  if not card then
    error("卡牌不存在：" .. tostring(cardId))
  end
  local cardConfig = requireConfig(cardId, "BaseCard")
  if type(cardConfig.quality_max) ~= "number" then
    error("BaseCard 配置缺少 quality_max：" .. tostring(cardId))
  end
  local quality = card.quality or 0
  if type(quality) ~= "number" or quality % 1 ~= 0 or quality < 0 then
    error("卡牌突破等级无效：" .. tostring(card.quality))
  end
  if quality >= cardConfig.quality_max then
    error("卡牌突破已满：" .. tostring(cardId))
  end
  local level = card.level
  if type(level) ~= "number" or level % 1 ~= 0 or level < 1 then
    error("卡牌等级无效：" .. tostring(level))
  end
  local qualityConfig = requireConfig(cardId * 1000 + quality, "BaseCardQualityUp")
  if type(qualityConfig.card_level_max) ~= "number" then
    error("BaseCardQualityUp 缺少 card_level_max：" .. tostring(cardId * 1000 + quality))
  end
  if level ~= qualityConfig.card_level_max then
    error("等级未达到突破要求：" .. level .. "/" .. qualityConfig.card_level_max)
  end
  local nextConfig = requireConfig(cardId * 1000 + quality + 1, "BaseCardQualityUp")
  if qualityConfig.cost == nil then
    error("缺少突破消耗配置：" .. tostring(cardId * 1000 + quality))
  end
  local costs = parseCostList(qualityConfig.cost, cardId * 1000 + quality)
  deductCosts(profile, costs, "突破材料")
  card.quality = quality + 1
  local attributes, power = recalcAttributes(card)
  local stamp = os.time()
  local granted = false
  for _, fashionId in ipairs(unlockFashionList(nextConfig.unlock_fashion_id, cardId * 1000 + quality + 1)) do
    if grantFashion(profile, card, fashionId, stamp) then
      granted = true
    end
  end
  profile.cardsDirty = true
  if #costs > 0 then
    profile.itemsDirty = true
  end
  if granted then
    profile.fashionDirty = true
  end
  profile.cardSyncKey = (profile.cardSyncKey or 0) + 1
  local updateInfo = {
    cardId = cardId,
    basic = {
      [CARD_BASE_QUALITY] = card.quality,
      [CARD_BASE_POWER] = power
    },
    attributes = clone(attributes),
    syncKey = profile.cardSyncKey
  }
  if granted then
    updateInfo.ownFashionIds = normalizedIdMap(card.ownFashionIds)
  end
  return {updateInfo = updateInfo}
end

local function skillLevelOf(skill2Level, skillId)
  if type(skill2Level) ~= "table" then
    return nil, nil
  end
  local value = skill2Level[skillId]
  if value ~= nil then
    return value, skillId
  end
  local textKey = tostring(skillId)
  value = skill2Level[textKey]
  if value ~= nil then
    return value, textKey
  end
  return nil, nil
end

local function skillInConfig(cardConfig, skillId)
  if cardConfig.normal_skill == skillId
      or cardConfig.special_skill == skillId
      or cardConfig.burst_skill == skillId then
    return true
  end
  if type(cardConfig.grow_skill_ids) == "table" then
    for _, id in ipairs(cardConfig.grow_skill_ids) do
      if id == skillId then
        return true
      end
    end
  end
  return false
end

local function applySkillUp(profile, cardId, skillId)
  local card = findCard(profile, cardId)
  if not card then
    error("卡牌不存在：" .. tostring(cardId))
  end
  local cardConfig = requireConfig(cardId, "BaseCard")
  local currentLevel, keyForm = skillLevelOf(card.skill2Level, skillId)
  if currentLevel == nil then
    if not skillInConfig(cardConfig, skillId) then
      error("技能未解锁：" .. tostring(skillId))
    end
    currentLevel = 0
  end
  if type(currentLevel) ~= "number" or currentLevel % 1 ~= 0 or currentLevel < 0 then
    error("技能等级无效：" .. tostring(skillId))
  end
  local skillConfig = requireConfig(skillId, "BaseSkill")
  if type(skillConfig.max_level) ~= "number" then
    error("BaseSkill 缺少 max_level：" .. tostring(skillId))
  end
  if currentLevel >= skillConfig.max_level then
    error("技能已满级：" .. tostring(skillId))
  end
  local target = currentLevel + 1
  local levelConfig = requireConfig(skillId * 1000 + target, "BaseSkillLevelUp")
  local quality = card.quality or 0
  if levelConfig.need_quality_level ~= nil then
    if type(levelConfig.need_quality_level) ~= "number" then
      error("BaseSkillLevelUp 的 need_quality_level 无效：" .. tostring(skillId * 1000 + target))
    end
    if quality < levelConfig.need_quality_level then
      error("突破等级不足，技能无法升级：" .. tostring(skillId) .. "（需要 " .. levelConfig.need_quality_level .. "）")
    end
  end
  local costs = parseCostList(levelConfig.cost, skillId * 1000 + target)
  if costs and #costs > 0 then
    deductCosts(profile, costs, "技能材料")
    profile.itemsDirty = true
  end
  card.skill2Level = card.skill2Level or {}
  if keyForm ~= nil then
    card.skill2Level[keyForm] = target
  else
    card.skill2Level[skillId] = target
  end
  local attributes, power = recalcAttributes(card)
  profile.cardsDirty = true
  profile.cardSyncKey = (profile.cardSyncKey or 0) + 1
  return {
    updateInfo = {
      cardId = cardId,
      basic = {
        [CARD_BASE_POWER] = power
      },
      skill2Level = {[skillId] = target},
      attributes = clone(attributes),
      syncKey = profile.cardSyncKey
    }
  }
end

local function effectValueHasStar(effectValue, star)
  if type(effectValue) ~= "string" then
    return false
  end
  for token in string.gmatch(effectValue, "[^|]+") do
    if tonumber(token) == star then
      return true
    end
  end
  return false
end

local function tryPayGradeCosts(profile, cardConfig, cardId, costs)
  local stacks = {}
  for _, item in ipairs(profile.items or {}) do
    if type(item) == "table" then
      table.insert(stacks, {item = item, count = item.count or 0})
    end
  end
  local function totalOf(itemId)
    local total = 0
    for _, stack in ipairs(stacks) do
      if stack.item.itemId == itemId then
        total = total + stack.count
      end
    end
    return total
  end
  local function deductSim(itemId, amount)
    local remaining = amount
    for _, stack in ipairs(stacks) do
      if remaining <= 0 then
        break
      end
      if stack.item.itemId == itemId and stack.count > 0 then
        local take = math.min(stack.count, remaining)
        stack.count = stack.count - take
        remaining = remaining - take
      end
    end
  end
  local universalList
  local function universalStacks()
    if universalList then
      return universalList
    end
    local star = cardConfig.star
    if type(star) ~= "number" then
      error("BaseCard 缺少 star：" .. tostring(cardId))
    end
    universalList = {}
    for index, stack in ipairs(stacks) do
      local itemConfig = TableData.GetConfig(stack.item.itemId, "BaseItem")
      if itemConfig and itemConfig.type == UNIVERSAL_CARD_ITEM_TYPE
          and effectValueHasStar(itemConfig.effect_value, star) then
        table.insert(universalList, {stack = stack, itemId = stack.item.itemId, index = index})
      end
    end
    table.sort(universalList, function(a, b)
      if a.itemId ~= b.itemId then
        return a.itemId < b.itemId
      end
      return a.index < b.index
    end)
    return universalList
  end
  for _, cost in ipairs(costs) do
    local itemConfig = requireConfig(cost.itemId, "BaseItem")
    if itemConfig.type == SAME_NAME_CARD_ITEM_TYPE then
      local owner = type(itemConfig.effect_value) == "string"
        and tonumber(itemConfig.effect_value:match("^(%d+)|")) or nil
      if owner ~= cardId then
        error("碎片不属于该卡牌：" .. tostring(cost.itemId))
      end
      local held = totalOf(cost.itemId)
      if held < cost.count then
        local universal = universalStacks()
        local universalTotal = 0
        for _, entry in ipairs(universal) do
          universalTotal = universalTotal + entry.stack.count
        end
        if held + universalTotal < cost.count then
          return false
        end
        deductSim(cost.itemId, held)
        local shortfall = cost.count - held
        for _, entry in ipairs(universal) do
          if shortfall <= 0 then
            break
          end
          local take = math.min(entry.stack.count, shortfall)
          entry.stack.count = entry.stack.count - take
          shortfall = shortfall - take
        end
      else
        deductSim(cost.itemId, cost.count)
      end
    else
      if totalOf(cost.itemId) < cost.count then
        return false
      end
      deductSim(cost.itemId, cost.count)
    end
  end
  for _, stack in ipairs(stacks) do
    if stack.count ~= (stack.item.count or 0) then
      stack.item.count = stack.count
    end
  end
  return true
end

local function applyGradeUp(profile, cardId, multi)
  local card = findCard(profile, cardId)
  if not card then
    error("卡牌不存在：" .. tostring(cardId))
  end
  local cardConfig = requireConfig(cardId, "BaseCard")
  if type(cardConfig.grade_max) ~= "number" then
    error("BaseCard 缺少 grade_max：" .. tostring(cardId))
  end
  local grade = card.grade or 0
  if type(grade) ~= "number" or grade % 1 ~= 0 or grade < 0 then
    error("卡牌星级无效：" .. tostring(card.grade))
  end
  if grade >= cardConfig.grade_max then
    error("卡牌已满星：" .. tostring(cardId))
  end
  local steps = 0
  local paidAny = false
  local unlocked = {}
  while grade < cardConfig.grade_max do
    local gradeConfig = requireConfig(cardId * 1000 + grade, "BaseCardGradeUp")
    local targetConfig = requireConfig(cardId * 1000 + grade + 1, "BaseCardGradeUp")
    if gradeConfig.cost == nil then
      error("缺少觉醒消耗配置：" .. tostring(cardId * 1000 + grade))
    end
    local costs = parseCostList(gradeConfig.cost, cardId * 1000 + grade)
    if not tryPayGradeCosts(profile, cardConfig, cardId, costs) then
      break
    end
    if #costs > 0 then
      paidAny = true
    end
    grade = grade + 1
    card.grade = grade
    steps = steps + 1
    local skillId = targetConfig.unlock_skill_id
    if skillId ~= nil and skillId ~= 0 then
      if type(skillId) ~= "number" or skillId % 1 ~= 0 then
        error("unlock_skill_id 无效：" .. tostring(cardId * 1000 + grade))
      end
      card.skill2Level = card.skill2Level or {}
      local existing = skillLevelOf(card.skill2Level, skillId)
      if existing == nil then
        card.skill2Level[skillId] = 0
        unlocked[skillId] = 0
      end
    end
    if not multi then
      break
    end
  end
  if steps == 0 then
    error("觉醒材料不足：" .. tostring(cardId))
  end
  local attributes, power = recalcAttributes(card)
  profile.cardsDirty = true
  if paidAny then
    profile.itemsDirty = true
  end
  profile.cardSyncKey = (profile.cardSyncKey or 0) + 1
  local updateInfo = {
    cardId = cardId,
    basic = {
      [CARD_BASE_GRADE] = grade,
      [CARD_BASE_POWER] = power
    },
    attributes = clone(attributes),
    syncKey = profile.cardSyncKey
  }
  if next(unlocked) then
    updateInfo.skill2Level = unlocked
  end
  return {updateInfo = updateInfo}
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

  growth.handlers.QualityUpCardReq = function(msg, head)
    if type(msg) ~= "table" then
      error("突破请求为空")
    end
    if type(msg.cardId) ~= "number" or msg.cardId % 1 ~= 0 then
      error("卡牌编号无效：" .. tostring(msg.cardId))
    end
    local cardId = msg.cardId
    return settle("QualityUpCardReq", head, function(profile)
      return applyQualityUp(profile, cardId)
    end)
  end

  growth.handlers.LevelupCardSkillReq = function(msg, head)
    if type(msg) ~= "table" then
      error("技能请求为空")
    end
    if type(msg.cardId) ~= "number" or msg.cardId % 1 ~= 0 then
      error("卡牌编号无效：" .. tostring(msg.cardId))
    end
    if type(msg.skillId) ~= "number" or msg.skillId % 1 ~= 0 then
      error("技能编号无效：" .. tostring(msg.skillId))
    end
    local cardId = msg.cardId
    local skillId = msg.skillId
    return settle("LevelupCardSkillReq", head, function(profile)
      return applySkillUp(profile, cardId, skillId)
    end)
  end

  growth.handlers.GradeUpCardReq = function(msg, head)
    if type(msg) ~= "table" then
      error("觉醒请求为空")
    end
    if type(msg.cardId) ~= "number" or msg.cardId % 1 ~= 0 then
      error("卡牌编号无效：" .. tostring(msg.cardId))
    end
    local cardId = msg.cardId
    return settle("GradeUpCardReq", head, function(profile)
      return applyGradeUp(profile, cardId, false)
    end)
  end

  growth.handlers.MultiGradeUpCardReq = function(msg, head)
    if type(msg) ~= "table" then
      error("连续觉醒请求为空")
    end
    if type(msg.cardId) ~= "number" or msg.cardId % 1 ~= 0 then
      error("卡牌编号无效：" .. tostring(msg.cardId))
    end
    local cardId = msg.cardId
    return settle("MultiGradeUpCardReq", head, function(profile)
      return applyGradeUp(profile, cardId, true)
    end)
  end

  return growth
end

return M
