local M = {}

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tableName .. " 配置：" .. tostring(id))
  end
  return config
end

local function appendCost(costs, text, multiplier)
  local tupleType, itemId, count = tostring(text):match("^(%d+):(%d+):(%d+)$")
  if not tupleType then
    error("消耗配置无法解析：" .. tostring(text))
  end
  tupleType = tonumber(tupleType)
  if tupleType ~= 1 then
    return
  end
  itemId = tonumber(itemId)
  count = tonumber(count) * (multiplier or 1)
  for _, cost in ipairs(costs) do
    if cost.itemId == itemId then
      cost.count = cost.count + count
      return
    end
  end
  table.insert(costs, {itemId = itemId, count = count})
end

local function findCard(profile, cardId)
  for _, card in ipairs(profile.cardList or {}) do
    if card.cardId == cardId then
      return card
    end
  end
  error("卡牌不存在：" .. tostring(cardId))
end

local function itemIdByUid(profile, uid)
  for _, item in ipairs(profile.items or {}) do
    if tostring(item.itemUid) == tostring(uid) then
      return item.itemId
    end
  end
  error("消耗物品 UID 不存在：" .. tostring(uid))
end

local function levelUpCosts(profile, msg)
  local card = findCard(profile, msg.cardId)
  local cardConfig = requireConfig(card.cardId, "BaseCard")
  local row = requireConfig(cardConfig.grow_cost_model_id * 1000 + card.level - 1, "BaseCardLevelUpCost")
  local costs = {}
  local count
  for uid, value in pairs(msg.itemUid2Count or {}) do
    if count ~= nil then
      error("升级事件包含多种经验道具")
    end
    count = value
    appendCost(costs, "1:" .. itemIdByUid(profile, uid) .. ":" .. value)
  end
  if not count then
    error("升级事件缺少经验道具")
  end
  appendCost(costs, "1:21000003:" .. count * row.cost_money)
  return costs
end

local function qualityCosts(profile, msg)
  local card = findCard(profile, msg.cardId)
  local row = requireConfig(card.cardId * 1000 + card.quality - 1, "BaseCardQualityUp")
  local costs = {}
  for _, text in ipairs(row.cost or {}) do
    appendCost(costs, text)
  end
  return costs
end

local function skillCosts(profile, msg, response)
  findCard(profile, msg.cardId)
  local target = response.updateInfo and response.updateInfo.skill2Level
  local level = target and (target[msg.skillId] or target[tostring(msg.skillId)])
  if not level then
    error("技能事件缺少目标等级")
  end
  local row = requireConfig(msg.skillId * 1000 + level, "BaseSkillLevelUp")
  local costs = {}
  for _, text in ipairs(row.cost or {}) do
    appendCost(costs, text)
  end
  return costs
end

local function shopCosts(profile, msg)
  local goodsId
  for _, shop in ipairs(profile.shopList or {}) do
    for _, grid in ipairs(shop.goods or {}) do
      if grid.gridId == msg.gridId then
        goodsId = grid.goodsId
        break
      end
    end
  end
  if not goodsId then
    error("商店事件缺少商品：" .. tostring(msg.gridId))
  end
  local row = requireConfig(goodsId, "BaseShopPool")
  local costs = {}
  appendCost(costs, row.sell_price, msg.num)
  return costs
end

local function stageCosts(_profile, msg)
  local row = requireConfig(msg.stageId, "BaseStage")
  local costs = {}
  for _, text in ipairs(row.cost or {}) do
    appendCost(costs, text)
  end
  return costs
end

local function energyCosts(profile, msg)
  local rows = TableData.GetTable("BaseBuyTime")
  if type(rows) ~= "table" then
    error("缺少 BaseBuyTime 配置表")
  end
  local costs = {}
  local final = profile.energyRecover or 0
  for index = final - msg.count + 1, final do
    local found
    for _, row in pairs(rows) do
      if row.type == 1 and row.start <= index and index <= row.finish then
        found = row
        break
      end
    end
    if not found then
      error("体力购买事件缺少阶梯：" .. tostring(index))
    end
    for _, text in ipairs(found.cost or {}) do
      appendCost(costs, text)
    end
  end
  return costs
end

local builders = {
  LevelupCardReq = levelUpCosts,
  QualityUpCardReq = qualityCosts,
  LevelupCardSkillReq = skillCosts,
  BuyShopGoodsReq = shopCosts,
  PrepareBattleReq = stageCosts,
  BuyCountResourceReq = energyCosts,
}

function M.new(store, tasks)
  if type(store) ~= "table" or type(store.load) ~= "function" or type(store.save) ~= "function" then
    error("OfflineProgress 需要存档 store")
  end
  if type(tasks) ~= "table" or type(tasks.record_event) ~= "function" then
    error("OfflineProgress 需要任务事件接口")
  end
  local progress = {}

  function progress.record(requestName, msg, response, head)
    local builder = builders[requestName]
    if not builder then
      return false
    end
    local sequence = type(head) == "table" and head.sequence or nil
    if sequence == nil or tostring(sequence) == "" then
      error("事务事件缺少 sequence")
    end
    local profile = store.load()
    local key = requestName .. ":" .. tostring(profile.transactionSession or 1) .. ":" .. tostring(sequence)
    profile.progressEvents = profile.progressEvents or {}
    if profile.progressEvents[key] then
      return false
    end
    local costs = builder(profile, msg or {}, response or {})
    for _, cost in ipairs(costs) do
      tasks.record_event(400, cost.itemId, cost.count)
    end
    profile = store.load()
    profile.progressEvents = profile.progressEvents or {}
    profile.progressEvents[key] = true
    store.save(profile)
    return true
  end

  return progress
end

return M
