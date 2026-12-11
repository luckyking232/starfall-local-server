local M = {}

local EXP_ITEM_ID = 21000022
local LEVEL_CONFIG_OFFSET = 70074000
local TUPLE_TYPE_ITEM = 1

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
    error("派遣请求缺少 sequence")
  end
  return tostring(sequence)
end

local function requireSession(store, session)
  if session == nil then
    local profile = store.load()
    session = type(profile) == "table" and profile.transactionSession or 1
  end
  if type(session) ~= "number" or session % 1 ~= 0 or session < 1 then
    error("派遣会话 session 无效")
  end
  return session
end

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tostring(tableName) .. " 配置：" .. tostring(id))
  end
  return config
end

local function parseReward(text)
  local tupleType, itemId, count = tostring(text):match("^(%d+):(%d+):(%d+)$")
  if not tupleType or tonumber(tupleType) ~= TUPLE_TYPE_ITEM then
    error("派遣奖励格式无效：" .. tostring(text))
  end
  itemId = tonumber(itemId)
  count = tonumber(count)
  if itemId < 1 or count < 1 then
    error("派遣奖励数值无效：" .. tostring(text))
  end
  requireConfig(itemId, "BaseItem")
  return itemId, count
end

local function allocateItemUid(profile)
  local nextUid = math.tointeger(profile.nextItemUid or 100000)
  if not nextUid then
    error("存档 nextItemUid 无效")
  end
  local used = {}
  for _, item in ipairs(profile.items or {}) do
    used[tostring(item.itemUid)] = true
  end
  repeat
    nextUid = nextUid + 1
  until not used[tostring(nextUid)]
  profile.nextItemUid = nextUid
  return nextUid
end

local function grantItem(profile, itemId, count)
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then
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
    expireStamp = 0,
  }
  table.insert(profile.items, item)
  return item
end

local function consumeItem(profile, itemId, count)
  local total = 0
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then
      total = total + (item.count or 0)
    end
  end
  if total < count then
    error("派遣额外消耗不足：" .. tostring(itemId) .. "，需要 " .. tostring(count))
  end
  local remaining = count
  for _, item in ipairs(profile.items) do
    if item.itemId == itemId and remaining > 0 then
      local taken = math.min(item.count or 0, remaining)
      item.count = item.count - taken
      remaining = remaining - taken
    end
  end
  for _, item in ipairs(profile.items) do
    if item.itemId == itemId then
      return item
    end
  end
end

local function maxDispatchLevel()
  local result = 1
  for _, config in pairs(TableData.GetTable("BaseDispatchLevel")) do
    result = math.max(result, config.level)
  end
  return result
end

function M.new(store, session, clock)
  if type(store) ~= "table" or type(store.load) ~= "function"
      or type(store.save) ~= "function" or type(store.settle_once) ~= "function" then
    error("OfflineDispatch 需要带事务的存档 store")
  end
  if clock ~= nil and type(clock) ~= "function" then
    error("派遣 clock 必须是函数")
  end
  local now = clock or os.time
  local sessionKey = requireSession(store, session)
  local dispatch = {handlers = {}, localSimulation = true}

  local function state(profile)
    local current = profile.dispatch
    if not current or current.localSimulation ~= true then
      error("派遣存档缺少 localSimulation 标记")
    end
    current.groups = current.groups or {}
    current.level = current.level or 1
    current.exp = current.exp or 0
    return current
  end

  function dispatch.initialize_profile()
    local profile = store.load()
    if not profile or not profile.actor then
      error("没有可初始化的派遣存档")
    end
    if not profile.dispatch then
      profile.dispatch = {localSimulation = true, level = 1, exp = 0, groups = {}}
      store.save(profile)
    end
    return state(profile)
  end

  local function groupResponse(group)
    return {
      groupId = group.groupId,
      rewardId = group.rewardId,
      cards = clone(group.cards),
      overStamp = group.overStamp,
      isExtra = group.isExtra,
    }
  end

  local function groupsResponse(current)
    local result = {}
    for _, group in pairs(current.groups) do
      table.insert(result, groupResponse(group))
    end
    table.sort(result, function(a, b) return a.groupId < b.groupId end)
    return result
  end

  local function teamConfig(groupId)
    local config = requireConfig(groupId, "BaseDispatchTeam")
    if type(config.job_num) ~= "table" or #config.job_num ~= 4 then
      error("派遣队伍需要 4 个职业位置：" .. tostring(groupId))
    end
    return config
  end

  local function rewardConfig(team, rewardId, level)
    local config = requireConfig(rewardId, "BaseDispatchReward")
    local allowed = false
    for _, groupId in ipairs(team.dispatch_reward or {}) do
      allowed = allowed or groupId == config.group_id
    end
    if not allowed then
      error("奖励不属于该派遣队伍：" .. tostring(rewardId))
    end
    if type(config.level_range) ~= "table" or #config.level_range ~= 2
        or level < config.level_range[1] or level >= config.level_range[2] then
      error("派遣等级不满足奖励范围：" .. tostring(rewardId))
    end
    if type(config.time) ~= "number" or config.time <= 0 then
      error("派遣时长配置无效：" .. tostring(rewardId))
    end
    return config
  end

  local function validateCards(profile, team, cards)
    if type(cards) ~= "table" or #cards ~= #team.job_num then
      error("派遣必须选择 4 张角色卡")
    end
    local used = {}
    for _, group in pairs(state(profile).groups) do
      for _, cardId in ipairs(group.cards) do
        used[cardId] = true
      end
    end
    for index, cardId in ipairs(cards) do
      if type(cardId) ~= "number" or cardId % 1 ~= 0 or used[cardId] then
        error("派遣角色重复或已在其他队伍：" .. tostring(cardId))
      end
      used[cardId] = true
      local card
      for _, candidate in ipairs(profile.cardList or {}) do
        if candidate.cardId == cardId then
          card = candidate
          break
        end
      end
      if not card then
        error("派遣角色不存在：" .. tostring(cardId))
      end
      local config = requireConfig(cardId, "BaseCard")
      if config.type ~= team.job_num[index] then
        error("派遣角色职业不匹配：" .. tostring(cardId))
      end
      if (card.level or 0) < (team.card_level or 1) then
        error("派遣角色等级不足：" .. tostring(cardId))
      end
      if (card.quality or 0) < (team.quality_level or 0) then
        error("派遣角色突破品质不足：" .. tostring(cardId))
      end
    end
  end

  local function settle(requestName, head, mutator)
    local key = "dispatch:" .. requestName .. ":" .. sessionKey .. ":" .. requireSequence(head)
    local _, result = store.settle_once(key, mutator)
    return result
  end

  dispatch.handlers.GetDispatchInfoReq = function(_msg)
    local current = state(store.load())
    return {groups = groupsResponse(current), level = current.level, exp = current.exp}
  end

  dispatch.handlers.StartDispatchInfoReq = function(msg, head)
    if type(msg) ~= "table" then
      error("派遣请求为空")
    end
    local team = teamConfig(msg.groupId)
    local current = state(store.load())
    local reward = rewardConfig(team, msg.rewardId, current.level)
    local extraPos = msg.extraPos or 0
    if type(extraPos) ~= "number" or extraPos % 1 ~= 0 or extraPos < 0
        or extraPos > #(reward.exadd_cost or {}) then
      error("额外消耗选项无效：" .. tostring(extraPos))
    end
    if current.level < team.dispatch_level then
      error("派遣等级不足，不能解锁该队伍：" .. tostring(msg.groupId))
    end
    if current.groups[msg.groupId] then
      error("该队伍派遣进行中或待领取：" .. tostring(msg.groupId))
    end
    validateCards(store.load(), team, msg.cards)
    return settle("StartDispatchInfoReq", head, function(profile)
      local saved = state(profile)
      if saved.groups[msg.groupId] then
        error("该队伍派遣进行中或待领取：" .. tostring(msg.groupId))
      end
      if saved.level < team.dispatch_level then
        error("派遣等级不足，不能解锁该队伍：" .. tostring(msg.groupId))
      end
      rewardConfig(team, msg.rewardId, saved.level)
      validateCards(profile, team, msg.cards)
      local group = {
        groupId = msg.groupId,
        rewardId = msg.rewardId,
        cards = clone(msg.cards),
        overStamp = now() + reward.time * 60,
        isExtra = extraPos > 0,
      }
      if group.isExtra then
        local itemId, count = parseReward(reward.exadd_cost[extraPos])
        consumeItem(profile, itemId, count)
        group.costItemId = itemId
        group.costCount = count
        profile.itemsDirty = true
      end
      saved.groups[group.groupId] = group
      return {groups = groupsResponse(saved)}
    end)
  end

  dispatch.handlers.RewardDispatchInfoReq = function(msg, head)
    if type(msg) ~= "table" then
      error("派遣领奖请求为空")
    end
    return settle("RewardDispatchInfoReq", head, function(profile)
      local current = state(profile)
      local group = current.groups[msg.groupId]
      if not group then
        error("没有可领取的派遣队伍：" .. tostring(msg.groupId))
      end
      if now() < group.overStamp then
        error("派遣尚未完成：" .. tostring(msg.groupId))
      end
      local config = rewardConfig(teamConfig(group.groupId), group.rewardId, current.level)
      local drops = {}
      local gainedExp = 0
      for _, texts in ipairs({config.reward, group.isExtra and config.exadd_reward or {}}) do
        for _, text in ipairs(texts) do
          local itemId, count = parseReward(text)
          local item = {tupleType = TUPLE_TYPE_ITEM, itemId = itemId, count = count, uid = 0}
          if itemId == EXP_ITEM_ID then
            gainedExp = gainedExp + count
          else
            item.uid = grantItem(profile, itemId, count).itemUid
          end
          table.insert(drops, {item = item, changeItem = {}, isNew = itemId ~= EXP_ITEM_ID})
        end
      end
      current.exp = current.exp + gainedExp
      while current.level < maxDispatchLevel() do
        local threshold = requireConfig(LEVEL_CONFIG_OFFSET + current.level, "BaseDispatchLevel").next_exp
        if current.exp < threshold then
          break
        end
        current.exp = current.exp - threshold
        current.level = current.level + 1
      end
      current.groups[group.groupId] = nil
      profile.itemsDirty = true
      return {drops = drops, groups = groupsResponse(current), level = current.level, exp = current.exp}
    end)
  end

  dispatch.handlers.CancelDispatchInfoReq = function(msg, head)
    if type(msg) ~= "table" then
      error("取消派遣请求为空")
    end
    return settle("CancelDispatchInfoReq", head, function(profile)
      local current = state(profile)
      local group = current.groups[msg.groupId]
      if not group then
        error("没有进行中的派遣队伍：" .. tostring(msg.groupId))
      end
      current.groups[msg.groupId] = nil
      local response = {groups = groupsResponse(current)}
      if group.costItemId then
        local item = grantItem(profile, group.costItemId, group.costCount)
        profile.itemsDirty = true
        response.returnItem = {
          tupleType = TUPLE_TYPE_ITEM,
          itemId = group.costItemId,
          count = group.costCount,
          uid = item.itemUid,
        }
      end
      return response
    end)
  end

  return dispatch
end

return M
