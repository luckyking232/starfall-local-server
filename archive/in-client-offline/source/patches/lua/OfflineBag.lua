local M = {}
local INT32_MAX = 2147483647
local UINT32_MAX = 4294967295
local ENERGY_ID = 21000004
local REWARD_RANGE_ERROR = "单笔奖励超出原ItemTuple数量范围"

local function integer(value)
  if type(value) == "string" and value:match("^%d+$") then return math.tointeger(value) end
  if type(value) == "number" then return math.tointeger(value) end
end

local function positiveCount(value)
  return type(value) == "number" and integer(value) and value > 0 and value <= INT32_MAX
end

local function ownerMatches(owner, uin)
  if owner == nil then return true end
  local id = integer(owner)
  return id == 0 or id and id > 0 and id == integer(uin)
end

local function config(id)
  return TableData.GetConfig(id, "BaseItem", true)
end

local function available(row, profile, now)
  local expiry, count = integer(row.expireStamp or 0), integer(row.count)
  local uid = integer(row.itemUid)
  return uid and uid > 0 and ownerMatches(row.uin, profile.actor.uin) and expiry and (expiry == 0 or expiry > now)
    and count and count > 0
end

local function findStack(profile, value, now)
  local uid = integer(value)
  assert(uid and uid > 0, "物品UID无效")
  local found
  for _, row in ipairs(profile.items or {}) do
    if integer(row.itemUid) == uid then
      assert(not found, "存档物品UID重复")
      found = row
    end
  end
  assert(found and available(found, profile, now), "物品未拥有、已过期或已耗尽")
  return found, uid
end

local function split(text, delimiter)
  assert(type(text) == "string" and #text > 0, "物品效果配置缺失")
  local parts, first = {}, 1
  while true do
    local at = text:find(delimiter, first, true)
    local entry = text:sub(first, at and at - 1 or #text)
    assert(#entry > 0, "物品效果配置含空奖项")
    parts[#parts + 1] = entry
    if not at then return parts end
    first = at + #delimiter
  end
end

local function selection(value, maximum)
  assert(type(value) == "string" and value:match("^%d+$"), "请选择有效的礼包选项")
  local index = integer(value)
  assert(index and index >= 1 and index <= maximum, "礼包选项超出范围")
  return index
end

local function noSelection(value)
  assert(value == nil or value == "nil" or value == "", "此道具没有选择参数")
end

function M.parse_permanent_item_reward(entry, multiplier, source)
  if type(entry) ~= "string" then return nil, source .. "奖项配置无效" end
  local kind, id, amount = entry:match("^(%d+):(%d+):(%d+)$")
  kind, id, amount = integer(kind), integer(id), integer(amount)
  if not kind or not id or id <= 0 or id > INT32_MAX or not amount or amount <= 0 then
    return nil, source .. "奖项配置无效"
  end
  if kind ~= 1 then return nil, source .. "实体创建与重复转换待实现", true end
  local row = config(id)
  if not row then return nil, source .. "奖项物品配置缺失" end
  if amount > INT32_MAX // multiplier then return nil, REWARD_RANGE_ERROR end
  if row.limitTime then
    return nil, "限期奖品到期时间的计算规则待核对", true
  end
  return {itemId = id, count = amount * multiplier}
end

local function rewardEntries(entries, multiplier, source)
  local result = {}
  for index = 1, #entries do
    local reward, reason, deferred = M.parse_permanent_item_reward(entries[index], multiplier, source)
    if deferred then return nil, reason end
    assert(reward, reason == REWARD_RANGE_ERROR and reason .. "，请分批使用" or reason)
    result[#result + 1] = reward
  end
  return result
end

local function rewardList(text, multiplier)
  return rewardEntries(split(text, "|"), multiplier, "礼包")
end

local function hasConversionItems(profile, itemId, needed, now)
  for _, row in ipairs(profile.items or {}) do
    if row.itemId == itemId and available(row, profile, now) then
      needed = needed - integer(row.count)
      if needed <= 0 then return true end
    end
  end
  return false
end

local function planOwnedCardChoice(profile, entry, count, now)
  local id, amount = entry:match("^2:(%d+):(%d+)$")
  id, amount = integer(id), integer(amount)
  assert(id and id > 0 and id <= INT32_MAX and amount and amount > 0, "自选角色奖项配置无效")
  if count ~= 1 or amount ~= 1 then return nil, "多份自选角色逐份转换规则待核对" end
  local definition = assert(TableData.GetConfig(id, "BaseCard", true), "自选角色配置缺失")
  local card
  for _, row in ipairs(profile.cardList or {}) do
    if row.cardId == id and ownerMatches(row.uin, profile.actor.uin) then
      assert(not card, "存档已有角色重复")
      card = row
    end
  end
  if not card then return nil, "自选角色首次发放的初态与通知待核对" end
  local uid, grade, limit = integer(card.cardUid), integer(card.grade), integer(definition.grade_max)
  assert(uid and uid > 0, "已有角色UID无效")
  assert(grade and grade >= 0 and limit and limit >= 0, "自选角色觉醒数据无效")

  -- The original preview treats the grade and fragment thresholds independently.
  local full = grade >= limit or definition.convert_item and hasConversionItems(profile, definition.convert_item, limit, now)
  local entries = definition.change_item
  if full then entries = definition.change_item_full end
  assert(type(entries) == "table" and #entries > 0, "自选角色转换配置缺失")
  local rewards, reason = rewardEntries(entries, 1, "自选角色转换")
  return rewards, reason, {tupleType = 2, itemId = id, count = 1, uid = uid}
end

local function planUse(profile, msg, now, batch)
  assert(type(msg) == "table" and positiveCount(msg.count), "使用数量必须为正整数")
  local row, uid = findStack(profile, msg.itemUid, now)
  assert(integer(row.count) >= msg.count, "指定物品堆数量不足")
  local definition = assert(config(row.itemId), "物品配置缺失")
  local level = integer(profile.actor.level)
  assert(level and level >= 1 and level >= (definition.useLevel or 1), "未达到物品使用等级")
  local kind, rewards, reason, cardItem = definition.type
  if batch then
    assert(kind == 107, "批量使用仅支持已核对的探索兑换材料")
    rewards, reason = rewardList(definition.effect_value, msg.count)
  elseif kind == 202 then
    local entries = split(definition.effect_value, "|")
    local index = selection(msg.params, #entries)
    if definition.select_type == 2 then
      assert(type(definition.view_item) == "table" and definition.view_item[index] == entries[index], "自选角色展示与奖项配置不一致")
      rewards, reason, cardItem = planOwnedCardChoice(profile, entries[index], msg.count, now)
    else
      rewards, reason = rewardList(entries[index], msg.count)
    end
  elseif kind == 205 then
    local groups = split(definition.effect_value, "&")
    rewards, reason = rewardList(groups[selection(msg.params, #groups)], msg.count)
  elseif kind == 2 or kind == 203 then
    noSelection(msg.params)
    rewards, reason = rewardList(definition.effect_value, msg.count)
  elseif kind == 201 then
    noSelection(msg.params)
    local entries = definition.view_item
    if type(entries) == "table" and #entries == 1 then
      local candidate = rewardList(entries[1], msg.count)
      if candidate and #candidate == 1 and candidate[1].itemId == ENERGY_ID then rewards = candidate end
    end
    if not rewards then reason = "随机掉落池缺分配表及抽样规则，暂挂" end
  elseif kind == 204 then
    reason = "兑换掉落池缺奖项和权重，暂挂"
  elseif kind == 11 or kind == 12 or kind == 13 then
    reason = "此类券的权益消费与发放待实现"
  else
    reason = "此物品的离线使用规则待核对"
  end
  if reason then return nil, reason end
  return {cost = {row = row, uid = uid, count = msg.count}, rewards = rewards, cardItem = cardItem}
end

local function planBatch(profile, msg, now)
  assert(type(msg) == "table" and type(msg.itemUid2Count) == "table", "缺少批量使用清单")
  local plans, seen = {}, {}
  for uid, count in pairs(msg.itemUid2Count) do
    local normalized = integer(uid)
    assert(normalized and normalized > 0 and not seen[normalized], "批量物品UID无效或重复")
    seen[normalized] = true
    local plan, reason = planUse(profile, {itemUid = uid, count = count}, now, true)
    if reason then return nil, reason end
    plans[#plans + 1] = plan
  end
  assert(#plans > 0, "批量使用清单为空")
  table.sort(plans, function(a,b) return a.cost.uid < b.cost.uid end)
  return plans
end

local function allocateUid(profile)
  local uid = integer(profile.nextItemUid or 100000)
  assert(uid and uid >= 0, "物品UID计数器无效")
  local used = {}
  for _, row in ipairs(profile.items or {}) do
    local current = integer(row.itemUid)
    if current then used[current] = true end
  end
  repeat
    assert(uid < math.maxinteger, "物品UID已到上限")
    uid = uid + 1
  until not used[uid]
  profile.nextItemUid = uid
  return uid
end

function M.grant_permanent_item(profile, reward, now)
  local expiry = 0 -- Limited reward creation remains deferred until its timestamp rule is evidenced.
  for _, row in ipairs(profile.items or {}) do
    if row.itemId == reward.itemId and integer(row.expireStamp or 0) == expiry
        and available(row, profile, now) then
      assert(integer(row.count) <= math.maxinteger - reward.count, "物品数量超出范围")
      row.count = integer(row.count) + reward.count
      return row
    end
  end
  local row = {itemUid = allocateUid(profile), itemId = reward.itemId, count = reward.count,
    uin = profile.actor.uin, expireStamp = expiry}
  profile.items = profile.items or {}
  profile.items[#profile.items + 1] = row
  return row
end

function M.single_permanent_cost(profile, itemId, amount, now)
  local stack
  for _, row in ipairs(profile.items or {}) do
    if row.itemId == itemId and available(row, profile, now) then
      if integer(row.expireStamp or 0) ~= 0 then return nil, "麦穗限期库存扣除规则待核对" end
      if stack then return nil, "麦穗多堆扣除顺序待核对" end
      stack = row
    end
  end
  if not stack or integer(stack.count) < amount then return nil, "可用丰收麦穗不足" end
  return findStack(profile, stack.itemUid, now)
end

function M.consume_item_stack(profile, stack, count)
  stack.count = integer(stack.count) - count
  if stack.count ~= 0 then return end
  for index, row in ipairs(profile.items) do
    if row == stack then table.remove(profile.items, index) return end
  end
end

local function applyPlans(profile, plans, energy, now)
  local rewards, order, consumed = {}, {}, {}
  for _, plan in ipairs(plans) do
    for _, reward in ipairs(plan.rewards) do
      local key = reward.itemId
      local current = rewards[key]
      if current then
        assert(current.count <= INT32_MAX - reward.count, "合并奖励超出原ItemTuple数量范围，请分批使用")
        current.count = current.count + reward.count
      else
        rewards[key] = {itemId = reward.itemId, count = reward.count}
        order[#order + 1] = key
      end
    end
  end
  local result = {items = {}}
  local cardItem = plans[1].cardItem
  local duplicate
  if cardItem then
    duplicate = {item = cardItem, changeItem = {}, isNew = false}
    result.items[1] = duplicate
  end
  for _, key in ipairs(order) do
    local reward, row = rewards[key]
    if reward.itemId == ENERGY_ID then
      assert(type(energy.add_in_profile) == "function", "缺少事务内体力结算接口")
      row = energy.add_in_profile(profile, reward.count, now)
    else
      row = M.grant_permanent_item(profile, reward, now)
    end
    local tuple = {tupleType = 1, itemId = reward.itemId, count = reward.count, uid = integer(row.itemUid)}
    if duplicate then
      duplicate.changeItem[#duplicate.changeItem + 1] = tuple
    else
      result.items[#result.items + 1] = {item = tuple, isNew = false}
    end
  end
  -- Keep all source UIDs reserved until every award has allocated its identity.
  for _, plan in ipairs(plans) do
    plan.cost.row.count = integer(plan.cost.row.count) - plan.cost.count
    consumed[plan.cost.row] = true
  end
  local retained = {}
  for _, row in ipairs(profile.items or {}) do
    if not consumed[row] or integer(row.count) ~= 0 then retained[#retained + 1] = row end
  end
  profile.items = retained
  profile.itemsDirty = true
  return result
end

function M.new(store, session, energy, clock)
  assert(type(store) == "table" and type(store.settle_once) == "function", "背包缺少事务存档")
  assert(type(session) == "number" and integer(session) and session > 0, "背包会话无效")
  session = integer(session)
  assert(type(energy) == "table", "背包缺少体力接口")
  local nowFn = clock or os.time
  local bag = {handlers = {}}
  local function transact(name, msg, head, planner)
    local sequence = type(head) == "table" and head.sequence
    assert(type(sequence) == "number" and integer(sequence) and sequence >= 0 and sequence <= UINT32_MAX,
      "背包请求序号无效")
    sequence = integer(sequence)
    local key = "bag:" .. name .. ":" .. session .. ":" .. sequence
    local profile = store.load()
    local receipt = (profile.processed_transactions or {})[key]
    if receipt then return receipt.result end
    local now = integer(nowFn())
    assert(now and now > 0, "背包结算时钟无效")
    local _, reason = planner(profile, msg, now)
    if reason then return {_offlineDisabledReason = reason} end
    local _, result = store.settle_once(key, function(current)
      local plans, deferred = planner(current, msg, now)
      assert(not deferred, deferred)
      return applyPlans(current, plans, energy, now)
    end)
    return result
  end
  bag.handlers.UseItemReq = function(msg, head)
    return transact("UseItemReq", msg, head, function(p,m,t)
      local plan, reason = planUse(p,m,t,false)
      return plan and {plan}, reason
    end)
  end
  bag.handlers.BatchUseItemsReq = function(msg, head)
    return transact("BatchUseItemsReq", msg, head, planBatch)
  end
  bag.handlers.SaleItemReq = function()
    return {_offlineDisabledReason = "原版物品表缺出售单价，暂挂"}
  end
  return bag
end

return M
