local M = {}

local BADGE_EXP_ITEM_CONFIG = 70010036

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
    error("徽章请求缺少 sequence，无法构造幂等键")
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
    error("徽章会话 session 必须为正整数：" .. tostring(session))
  end
  return session
end

local function normalizeUid(value)
  if type(value) == "number" then
    local integer = math.tointeger(value)
    if not integer or integer < 1 then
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
      if integer < 1 then
        return nil
      end
      return string.format("%d", integer)
    end
    if digits:match("^0+$") then
      return nil
    end
    return digits
  end
  return nil
end

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tableName .. " 配置：" .. tostring(id))
  end
  return config
end

local function gameCoinId()
  if type(COMMON_ITEM_ID) ~= "table" or type(COMMON_ITEM_ID.GAME_COIN) ~= "number" then
    error("缺少 COMMON_ITEM_ID.GAME_COIN 定义")
  end
  return COMMON_ITEM_ID.GAME_COIN
end

local function findBadge(profile, uid)
  for _, badge in ipairs(profile.badges or {}) do
    if type(badge) == "table" and normalizeUid(badge.badgeUid) == uid then
      return badge
    end
  end
  return nil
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

local function splitColon(text)
  if type(text) ~= "string" then
    return {}
  end
  local parts = {}
  for token in string.gmatch(text, "[^:]+") do
    table.insert(parts, token)
  end
  return parts
end

-- BaseBadgeAttribute.value / BaseBadgeSuit.add_attr 均为 "addType:attrId:value"
local function parseAttrTuple(text, owner)
  local parts = splitColon(text)
  local addType, attrId, value = tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3])
  if #parts ~= 3 or not addType or not attrId or not value then
    error("属性配置无法解析：" .. tostring(owner) .. "（" .. tostring(text) .. "）")
  end
  if addType ~= 1 and addType ~= 2 then
    error("属性加成类型未知：" .. tostring(owner) .. "（addType=" .. tostring(addType) .. "）")
  end
  return addType, attrId, value
end

local function levelOf(levels, attrId)
  if type(levels) ~= "table" then
    return nil
  end
  local value = levels[attrId]
  if value ~= nil then
    return value, attrId
  end
  local textKey = tostring(attrId)
  value = levels[textKey]
  if value ~= nil then
    return value, textKey
  end
  return nil, nil
end

local function setLevel(levels, attrId, level)
  local _, keyForm = levelOf(levels, attrId)
  if keyForm ~= nil then
    levels[keyForm] = level
  else
    levels[attrId] = level
  end
end

local function badgeConfigOf(badge)
  return requireConfig(badge.badgeId, "BaseBadge")
end

local function badgeTypeOf(config, badgeId)
  local badgeType = config.type
  if type(badgeType) ~= "number" or badgeType % 1 ~= 0 or badgeType < 1 or badgeType > 3 then
    error("BaseBadge 部位类型无效：" .. tostring(badgeId) .. "（type=" .. tostring(badgeType) .. "）")
  end
  return badgeType
end

local function mergeAttr(flat, percent, addType, attrId, value)
  if addType == 1 then
    flat[attrId] = (flat[attrId] or 0) + value
  else
    percent[attrId] = (percent[attrId] or 0) + value
  end
end

-- 单枚徽章的主/副属性贡献：value + value_add * attributeLevels[attrId]
local function accumulateBadge(badge, flat, percent)
  local attrIds = {badge.mainAttribute}
  for _, viceId in ipairs(badge.viceAttributes or {}) do
    table.insert(attrIds, viceId)
  end
  for _, attrId in ipairs(attrIds) do
    if type(attrId) ~= "number" then
      error("徽章属性 id 无效：" .. tostring(attrId))
    end
    local config = requireConfig(attrId, "BaseBadgeAttribute")
    local addType, targetId, value = parseAttrTuple(config.value, attrId)
    local level = levelOf(badge.attributeLevels, attrId) or 0
    local total = value + (config.value_add or 0) * level
    mergeAttr(flat, percent, addType, targetId, total)
  end
end

local function suitContains(suit, badgeId)
  for _, id in ipairs(suit.badge_ids or {}) do
    if id == badgeId then
      return true
    end
  end
  return false
end

-- 与 BadgeMgr.CheckSuit 一致：按已穿戴徽章的不同部位统计套装件数
local function accumulateSuits(wornList, flat, percent)
  local candidates = {}
  local seen = {}
  for _, worn in ipairs(wornList) do
    local groupId = worn.config.suit_group_id
    if groupId ~= nil then
      local group = requireConfig(groupId, "BaseBadgeSuitGroup")
      for _, suitId in ipairs(group.suit_id or {}) do
        if not seen[suitId] then
          seen[suitId] = true
          table.insert(candidates, suitId)
        end
      end
    end
  end
  local active = {}
  for _, suitId in ipairs(candidates) do
    local suit = requireConfig(suitId, "BaseBadgeSuit")
    if type(suit.equip_num) ~= "number" then
      error("BaseBadgeSuit 缺少 equip_num：" .. tostring(suitId))
    end
    local types = {}
    local count = 0
    for _, worn in ipairs(wornList) do
      if suitContains(suit, worn.badge.badgeId) and not types[worn.type] then
        types[worn.type] = true
        count = count + 1
      end
    end
    if count >= suit.equip_num then
      table.insert(active, suitId)
      for _, entry in ipairs(suit.add_attr or {}) do
        mergeAttr(flat, percent, parseAttrTuple(entry, suitId))
      end
    end
  end
  table.sort(active)
  return active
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

-- 重算穿戴派生数据：wearBadgeUids 顺序保持，其余全量重建
local function refreshCard(profile, card)
  card.wearBadgeUids = card.wearBadgeUids or {}
  local wornList = {}
  for _, uid in ipairs(card.wearBadgeUids) do
    local badge = findBadge(profile, normalizeUid(uid))
    if not badge then
      error("卡牌穿戴的徽章不存在：" .. tostring(uid))
    end
    local config = badgeConfigOf(badge)
    table.insert(wornList, {badge = badge, config = config, type = badgeTypeOf(config, badge.badgeId)})
  end
  local badgeId2Levels = {}
  local flat, percent = {}, {}
  for _, worn in ipairs(wornList) do
    badgeId2Levels[worn.badge.badgeId] = worn.badge.level
    accumulateBadge(worn.badge, flat, percent)
  end
  local suitIds = accumulateSuits(wornList, flat, percent)
  local attrIds = {}
  for attrId in pairs(flat) do
    table.insert(attrIds, attrId)
  end
  for attrId in pairs(percent) do
    if flat[attrId] == nil then
      table.insert(attrIds, attrId)
    end
  end
  table.sort(attrIds)
  local badgeAttributes = {}
  for _, attrId in ipairs(attrIds) do
    table.insert(badgeAttributes, string.format("%d:%d:%d", attrId, flat[attrId] or 0, percent[attrId] or 0))
  end
  card.badgeId2Levels = badgeId2Levels
  card.badgeSuitIds = suitIds
  card.badgeAttributes = badgeAttributes
  local noBadge = clone(card)
  noBadge.badgeAttributes = nil
  card.attributes = calculatorAttr(noBadge)
  card.power = computePower(card)
end

local function removeWornUid(card, uid)
  local kept = {}
  for _, wornUid in ipairs(card.wearBadgeUids or {}) do
    if normalizeUid(wornUid) ~= uid then
      table.insert(kept, wornUid)
    end
  end
  card.wearBadgeUids = kept
end

local function validateCardId(cardId)
  if type(cardId) ~= "number" or cardId % 1 ~= 0 then
    error("卡牌编号无效：" .. tostring(cardId))
  end
end

local function validateUidList(list)
  if type(list) ~= "table" then
    error("徽章 uid 列表缺失")
  end
  local count = 0
  for key in pairs(list) do
    if type(key) ~= "number" or key % 1 ~= 0 or key < 1 then
      error("徽章 uid 列表包含非法键：" .. tostring(key))
    end
    count = count + 1
  end
  if count == 0 then
    error("徽章 uid 列表为空")
  end
  if count ~= #list then
    error("徽章 uid 列表必须是连续数组")
  end
  local seen = {}
  local uids = {}
  for _, raw in ipairs(list) do
    local uid = normalizeUid(raw)
    if not uid then
      error("徽章 uid 非法：" .. tostring(raw))
    end
    if seen[uid] then
      error("徽章 uid 重复：" .. uid)
    end
    seen[uid] = true
    table.insert(uids, uid)
  end
  return uids
end

local function badgeExpItemSet()
  local fixed = requireConfig(BADGE_EXP_ITEM_CONFIG, "BaseFixed")
  if type(fixed.array_value) ~= "string" then
    error("BaseFixed 缺少 array_value：" .. BADGE_EXP_ITEM_CONFIG)
  end
  local set = {}
  for token in string.gmatch(fixed.array_value, "[^|]+") do
    local itemId = tonumber(token)
    if not itemId then
      error("BaseFixed 经验道具配置无法解析：" .. tostring(token))
    end
    set[itemId] = true
  end
  if not next(set) then
    error("BaseFixed 经验道具集合为空：" .. BADGE_EXP_ITEM_CONFIG)
  end
  return set
end

-- vice_type 语义与 BadgeWindow.SetTempLv 一致：到达新等级时按新等级行的
-- vice_type 处理——1 新增一条副属性（T(1254)），2 提升一条已有副属性（T(1253)）。
-- 原服务器随机选择，离线实现确定性：新增取 vice_attribute 池内首个未拥有项，
-- 提升取 viceAttributes 首条。
local function applyViceType(badge, config, viceType)
  if viceType == nil or viceType == 0 then
    return
  end
  badge.viceAttributes = badge.viceAttributes or {}
  badge.attributeLevels = badge.attributeLevels or {}
  if viceType == 1 then
    local pool = config.vice_attribute
    if type(pool) ~= "table" then
      error("BaseBadge 缺少 vice_attribute：" .. tostring(config.id))
    end
    local owned = {}
    for _, viceId in ipairs(badge.viceAttributes) do
      owned[tonumber(viceId) or viceId] = true
    end
    for _, entry in ipairs(pool) do
      local attrId = tonumber(splitColon(entry)[1])
      if not attrId then
        error("vice_attribute 配置无法解析：" .. tostring(entry))
      end
      if not owned[attrId] then
        table.insert(badge.viceAttributes, attrId)
        if levelOf(badge.attributeLevels, attrId) == nil then
          setLevel(badge.attributeLevels, attrId, 0)
        end
        return
      end
    end
    return
  end
  if viceType == 2 then
    local first = badge.viceAttributes[1]
    if first ~= nil then
      local current = levelOf(badge.attributeLevels, first) or 0
      setLevel(badge.attributeLevels, first, current + 1)
    end
    return
  end
  error("未知 vice_type：" .. tostring(viceType))
end

function M.new(store, session)
  if type(store) ~= "table" or type(store.settle_once) ~= "function" then
    error("OfflineBadges 需要带 settle_once 的存档 store")
  end
  local sessionKey = requireSession(store, session)
  local badges = {handlers = {}}

  local function settle(requestName, head, mutator)
    local key = "badge:" .. requestName .. ":" .. sessionKey .. ":" .. requireSequence(head)
    local _, result = store.settle_once(key, mutator)
    return result
  end

  local function markBadgesDirty(profile)
    profile.badgesDirty = true
    profile.badgeSyncKey = (profile.badgeSyncKey or 0) + 1
  end

  local function markCardsDirty(profile)
    profile.cardsDirty = true
    profile.cardSyncKey = (profile.cardSyncKey or 0) + 1
  end

  badges.handlers.WearBadgeReq = function(msg, head)
    if type(msg) ~= "table" then
      error("穿戴请求为空")
    end
    validateCardId(msg.cardId)
    local uids = validateUidList(msg.badgeUidLst)
    local cardId = msg.cardId
    return settle("WearBadgeReq", head, function(profile)
      local card = findCard(profile, cardId)
      if not card then
        error("卡牌不存在：" .. tostring(cardId))
      end
      card.wearBadgeUids = card.wearBadgeUids or {}
      local entries = {}
      local requestTypes = {}
      for _, uid in ipairs(uids) do
        local badge = findBadge(profile, uid)
        if not badge then
          error("未拥有徽章：" .. uid)
        end
        local config = badgeConfigOf(badge)
        local badgeType = badgeTypeOf(config, badge.badgeId)
        if badge.wearCardId == card.cardId then
          error("徽章已穿戴在该卡：" .. uid)
        end
        if requestTypes[badgeType] then
          error("同类型徽章不能同时穿戴：" .. tostring(badgeType))
        end
        requestTypes[badgeType] = true
        table.insert(entries, {badge = badge, config = config, type = badgeType})
      end
      local wornInfos = {}
      local replacedInfos = {}
      local affectedCards = {}
      for _, entry in ipairs(entries) do
        local badge = entry.badge
        if badge.wearCardId ~= 0 then
          local source = findCard(profile, badge.wearCardId)
          if not source then
            error("徽章穿戴的卡不存在：" .. tostring(badge.wearCardId))
          end
          removeWornUid(source, normalizeUid(badge.badgeUid))
          affectedCards[source.cardId] = source
        end
        local slotTaken = {}
        for _, wornUid in ipairs(card.wearBadgeUids) do
          local wornBadge = findBadge(profile, normalizeUid(wornUid))
          if not wornBadge then
            error("卡牌穿戴的徽章不存在：" .. tostring(wornUid))
          end
          local wornConfig = badgeConfigOf(wornBadge)
          if badgeTypeOf(wornConfig, wornBadge.badgeId) == entry.type then
            table.insert(slotTaken, wornBadge)
          end
        end
        for _, wornBadge in ipairs(slotTaken) do
          wornBadge.wearCardId = 0
          removeWornUid(card, normalizeUid(wornBadge.badgeUid))
          table.insert(replacedInfos, clone(wornBadge))
        end
        badge.wearCardId = card.cardId
        table.insert(card.wearBadgeUids, badge.badgeUid)
        table.insert(wornInfos, clone(badge))
      end
      refreshCard(profile, card)
      affectedCards[card.cardId] = card
      for _, source in pairs(affectedCards) do
        if source ~= card then
          refreshCard(profile, source)
        end
      end
      markBadgesDirty(profile)
      markCardsDirty(profile)
      local badgeInfos = {}
      for _, info in ipairs(wornInfos) do
        table.insert(badgeInfos, info)
      end
      for _, info in ipairs(replacedInfos) do
        table.insert(badgeInfos, info)
      end
      local cardIds = {}
      for affectedCardId in pairs(affectedCards) do
        table.insert(cardIds, affectedCardId)
      end
      table.sort(cardIds)
      local cardInfos = {}
      for _, affectedCardId in ipairs(cardIds) do
        table.insert(cardInfos, clone(affectedCards[affectedCardId]))
      end
      return {badgeInfos = badgeInfos, cardInfos = cardInfos}
    end)
  end

  badges.handlers.TakeoffBadgeReq = function(msg, head)
    if type(msg) ~= "table" then
      error("卸下请求为空")
    end
    validateCardId(msg.cardId)
    local uids = validateUidList(msg.badgeUidLst)
    local cardId = msg.cardId
    return settle("TakeoffBadgeReq", head, function(profile)
      local card = findCard(profile, cardId)
      if not card then
        error("卡牌不存在：" .. tostring(cardId))
      end
      local taken = {}
      for _, uid in ipairs(uids) do
        local badge = findBadge(profile, uid)
        if not badge then
          error("未拥有徽章：" .. uid)
        end
        if badge.wearCardId ~= card.cardId then
          error("徽章未穿戴在该卡：" .. uid)
        end
        badge.wearCardId = 0
        removeWornUid(card, uid)
        table.insert(taken, clone(badge))
      end
      refreshCard(profile, card)
      markBadgesDirty(profile)
      markCardsDirty(profile)
      return {badgeInfo = taken, cardInfo = clone(card)}
    end)
  end

  badges.handlers.LevelupBadgeReq = function(msg, head)
    if type(msg) ~= "table" then
      error("升级请求为空")
    end
    local badgeUid = normalizeUid(msg.badgeUid)
    if not badgeUid then
      error("徽章 uid 非法：" .. tostring(msg.badgeUid))
    end
    if type(msg.itemUid2Count) ~= "table" then
      error("升级请求缺少消耗物品")
    end
    local spends = {}
    for key, count in pairs(msg.itemUid2Count) do
      local uid = normalizeUid(key)
      if not uid then
        error("消耗物品 uid 非法：" .. tostring(key))
      end
      if type(count) ~= "number" or count % 1 ~= 0 or count < 1 then
        error("消耗数量非法：" .. tostring(count))
      end
      table.insert(spends, {uid = uid, count = count})
    end
    if #spends == 0 then
      error("升级消耗物品为空")
    end
    return settle("LevelupBadgeReq", head, function(profile)
      local badge = findBadge(profile, badgeUid)
      if not badge then
        error("未拥有徽章：" .. badgeUid)
      end
      local config = badgeConfigOf(badge)
      local levelMax = config.level_max
      local growModelId = config.grow_model_id
      if type(levelMax) ~= "number" or type(growModelId) ~= "number" then
        error("BaseBadge 配置缺少成长字段：" .. tostring(badge.badgeId))
      end
      local level = badge.level
      if type(level) ~= "number" or level % 1 ~= 0 or level < 0 then
        error("徽章等级无效：" .. tostring(badge.level))
      end
      if level >= levelMax then
        error("徽章已满级：" .. badgeUid)
      end
      local expItems = badgeExpItemSet()
      local totalExp = 0
      for _, spend in ipairs(spends) do
        local item = findItemByUid(profile.items, spend.uid)
        if not item then
          error("未知道具：" .. spend.uid)
        end
        if not expItems[item.itemId] then
          error("道具不能用于徽章升级：" .. tostring(item.itemId))
        end
        local itemConfig = requireConfig(item.itemId, "BaseItem")
        local per = tonumber(itemConfig.effect_value)
        if not per or per <= 0 then
          error("BaseItem 缺少经验值：" .. tostring(item.itemId))
        end
        if type(item.count) ~= "number" or item.count < spend.count then
          error("材料不足：" .. tostring(item.itemId))
        end
        totalExp = totalExp + per * spend.count
      end
      local levelRow = requireConfig(growModelId * 1000 + level, "BaseBadgeLevelUp")
      if type(levelRow.cost_money) ~= "number" then
        error("BaseBadgeLevelUp 缺少 cost_money：" .. tostring(growModelId * 1000 + level))
      end
      local coinId = gameCoinId()
      local gold = totalExp * levelRow.cost_money
      if totalCountByItemId(profile.items, coinId) < gold then
        error("金币不足：" .. tostring(gold))
      end
      for _, spend in ipairs(spends) do
        local item = findItemByUid(profile.items, spend.uid)
        item.count = item.count - spend.count
      end
      deductByItemId(profile.items, coinId, gold)
      local exp = (badge.exp or 0) + totalExp
      while level < levelMax do
        local row = requireConfig(growModelId * 1000 + level, "BaseBadgeLevelUp")
        if type(row.next_exp) ~= "number" then
          error("BaseBadgeLevelUp 缺少 next_exp：" .. tostring(growModelId * 1000 + level))
        end
        if row.next_exp == 0 or exp < row.next_exp then
          break
        end
        exp = exp - row.next_exp
        level = level + 1
        local newRow = requireConfig(growModelId * 1000 + level, "BaseBadgeLevelUp")
        applyViceType(badge, config, newRow.vice_type)
      end
      badge.level = level
      badge.exp = exp
      badge.costGold = (badge.costGold or 0) + gold
      badge.attributeLevels = badge.attributeLevels or {}
      setLevel(badge.attributeLevels, badge.mainAttribute, level)
      markBadgesDirty(profile)
      profile.itemsDirty = true
      local response = {badgeInfo = clone(badge)}
      if badge.wearCardId ~= 0 then
        local card = findCard(profile, badge.wearCardId)
        if not card then
          error("徽章穿戴的卡不存在：" .. tostring(badge.wearCardId))
        end
        refreshCard(profile, card)
        markCardsDirty(profile)
        response.cardInfo = clone(card)
      end
      return response
    end)
  end

  badges.handlers.SetBadgeLockStateReq = function(msg, head)
    if type(msg) ~= "table" then
      error("锁定请求为空")
    end
    local badgeUid = normalizeUid(msg.badgeUid)
    if not badgeUid then
      error("徽章 uid 非法：" .. tostring(msg.badgeUid))
    end
    if type(msg.locked) ~= "boolean" then
      error("locked 必须是布尔值：" .. tostring(msg.locked))
    end
    local locked = msg.locked
    return settle("SetBadgeLockStateReq", head, function(profile)
      local badge = findBadge(profile, badgeUid)
      if not badge then
        error("未拥有徽章：" .. badgeUid)
      end
      badge.locked = locked
      markBadgesDirty(profile)
      return {badgeUid = badge.badgeUid, locked = locked}
    end)
  end

  return badges
end

return M
