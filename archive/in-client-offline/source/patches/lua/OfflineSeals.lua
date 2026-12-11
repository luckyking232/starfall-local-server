local M = {}

-- The archived account has these four rows, with zero as the observed empty state.
local JOBS = {1, 2, 4, 5}
local EMPTY_FIELDS = {bigSealLevel = 0, bigSealQuality = 0, bigSealAddUpLevel = 0}
local INT32_MAX = 2147483647
local ITEM_TUPLE = 1
local FULL_PROBABILITY = 10000

local function integer(value)
  if type(value) == "number" or type(value) == "string" and value:match("^%d+$") then
    return math.tointeger(value)
  end
end

local function int32(value, minimum)
  return type(value) == "number" and integer(value) and value >= minimum and value <= INT32_MAX
end

local function belongsTo(owner, uin)
  if owner == nil then return true end
  local ownerId = integer(owner)
  return ownerId == 0 or ownerId and ownerId > 0 and ownerId == integer(uin)
end

local function config(id, name)
  return TableData.GetConfig(id, name, true)
end

local function jobConfig(job)
  for _, row in pairs(TableData.GetTable("BaseSealJob")) do
    if row.job == job then return row end
  end
  error("印章职业无效：" .. tostring(job))
end

local function findWear(profile, job)
  for _, row in ipairs(profile.wearInfos or {}) do
    if row.job == job and belongsTo(row.uin, profile.actor.uin) then return row end
  end
end

local function completeWearRows(profile)
  local changed = false
  local rows = {}
  profile.wearInfos = profile.wearInfos or {}
  for _, job in ipairs(JOBS) do
    local row = findWear(profile, job)
    if not row then
      row = {job = job}
      table.insert(profile.wearInfos, row)
      changed = true
    end
    if row.uin == nil or integer(row.uin) == 0 then
      row.uin = profile.actor.uin
      changed = true
    end
    if row.sealIds == nil then
      row.sealIds = {}
      changed = true
    end
    for name, default in pairs(EMPTY_FIELDS) do
      if row[name] == nil then
        row[name] = default
        changed = true
      end
    end
    table.insert(rows, row)
  end
  return rows, changed
end

function M.battle_fields(profile)
  local allSealIds, sealBigAttrs = {}, {}
  for _, job in ipairs(JOBS) do
    local row = findWear(profile, job)
    if row then
      for _, id in ipairs(row.sealIds or {}) do
        table.insert(allSealIds, id)
      end
      table.insert(sealBigAttrs, string.format("%d:%d:%d:%d", job, row.bigSealLevel or 0,
        row.bigSealQuality or 0, row.bigSealAddUpLevel or 0))
    end
  end
  return allSealIds, sealBigAttrs
end

local function usableCount(item, id, timestamp, uin)
  if item.itemId ~= id or not belongsTo(item.uin, uin) then return 0 end
  local uid = integer(item.itemUid)
  local expiry = integer(item.expireStamp or 0)
  local count = integer(item.count)
  if uid and uid > 0 and expiry and (expiry == 0 or expiry > timestamp) and count and count > 0 then
    return count
  end
  return 0
end

local function hasItems(profile, id, needed, timestamp)
  for _, item in ipairs(profile.items or {}) do
    needed = needed - usableCount(item, id, timestamp, profile.actor.uin)
    if needed <= 0 then return true end
  end
  return false
end

local function smallSeal(id)
  assert(int32(id, 1), "印章编号无效")
  local seal = config(id, "BaseSeal")
  local item = seal and config(id, "BaseItem")
  assert(item and item.type == 16, "小印章配置无效：" .. tostring(id))
  return seal
end

local function addCosts(costs, list, multiplier)
  assert(type(list) == "table" and #list > 0, "印章成本配置缺失")
  for _, entry in ipairs(list) do
    local itemId, amount = entry:match("^1:(%d+):(%d+)$")
    itemId, amount = tonumber(itemId), tonumber(amount)
    assert(itemId and amount and amount > 0, "印章成本配置无效：" .. tostring(entry))
    costs[itemId] = (costs[itemId] or 0) + amount * multiplier
  end
end

local function checkCosts(profile, costs, timestamp)
  for id, count in pairs(costs) do
    assert(hasItems(profile, id, count, timestamp), "印章所需物品不足：" .. tostring(id))
  end
end

local function takeCosts(profile, costs, timestamp)
  local retained = {}
  for _, item in ipairs(profile.items or {}) do
    local needed = costs[item.itemId] or 0
    local available = needed > 0 and usableCount(item, item.itemId, timestamp, profile.actor.uin) or 0
    local take = math.min(needed, available)
    if take > 0 then
      item.count = available - take
      costs[item.itemId] = needed - take
    end
    if take == 0 or item.count > 0 then
      table.insert(retained, item)
    end
  end
  for _, remaining in pairs(costs) do
    assert(remaining == 0, "印章消耗未能完整扣除")
  end
  profile.items = retained
  profile.itemsDirty = true
end

local function grantSeal(profile, itemId, count, timestamp)
  for _, item in ipairs(profile.items or {}) do
    local quantity = usableCount(item, itemId, timestamp, profile.actor.uin)
    -- A newly created seal has no expiry. Only stack it with the same expiry.
    if quantity > 0 and integer(item.expireStamp or 0) == 0 then
      assert(quantity <= math.maxinteger - count, "印章库存超出范围")
      item.count = quantity + count
      return integer(item.itemUid)
    end
  end

  local nextUid = integer(profile.nextItemUid or 100000)
  assert(nextUid and nextUid >= 0, "存档物品 UID 无效")
  local used = {}
  for _, item in ipairs(profile.items or {}) do
    local uid = integer(item.itemUid)
    if uid then used[uid] = true end
  end
  repeat
    assert(nextUid < math.maxinteger, "印章库存 UID 超出范围")
    nextUid = nextUid + 1
  until not used[nextUid]
  profile.nextItemUid = nextUid
  profile.items = profile.items or {}
  table.insert(profile.items, {itemUid = nextUid, uin = profile.actor.uin, itemId = itemId, count = count, expireStamp = 0})
  return nextUid
end

local function unavailable(reason)
  return {_offlineDisabledReason = reason}
end

local function replaceWorn(profile, msg, timestamp)
  local job = jobConfig(msg.job)
  local row = assert(findWear(profile, msg.job), "存档缺少印章职业行")
  local ids = msg.sealIds
  if ids == nil then ids = {} end
  assert(type(ids) == "table" and #ids <= #job.holes, "印章孔位列表无效")
  local used, selected = {}, {}
  for index, id in pairs(ids) do
    assert(int32(index, 1) and index <= #ids, "印章孔位列表不连续")
    local seal = smallSeal(id)
    local hole = seal.attr_type
    local valid = false
    for _, available in ipairs(job.holes) do
      if available == hole then valid = true; break end
    end
    assert(seal.job == msg.job and valid and not used[hole], "印章职业或孔位不匹配，或重复佩戴")
    assert(hasItems(profile, id, 1, timestamp), "小印章未持有或已过期：" .. tostring(id))
    used[hole], selected[index] = true, id
  end
  for index = 1, #ids do
    assert(selected[index] ~= nil, "印章孔位列表不连续")
  end
  row.sealIds = selected
  profile.sealWearDirty = true
  return {wearInfo = row}
end

local function removeWorn(profile, msg)
  jobConfig(msg.job)
  local row = assert(findWear(profile, msg.job), "存档缺少印章职业行")
  local id = msg.sealId
  if id == nil then id = 0 end
  assert(int32(id, 0), "印章编号无效")
  if id ~= 0 then
    assert(smallSeal(id).job == msg.job, "印章职业不匹配")
    local index
    for position, worn in ipairs(row.sealIds) do
      if worn == id then index = position; break end
    end
    assert(index, "未佩戴该印章")
    table.remove(row.sealIds, index)
  else
    row.sealIds = {}
  end
  profile.sealWearDirty = true
  return {wearInfo = row}
end

local function compositePlan(profile, msg, timestamp)
  local id, count = msg.sealId, msg.count
  local seal = smallSeal(id)
  assert(seal.next_seal_id and seal.next_seal_id ~= id, "印章已达最高级")
  smallSeal(seal.next_seal_id)
  local unitCost = seal.cost_seal
  assert(int32(unitCost, 1) and int32(count, 1) and count % unitCost == 0, "合成材料数无效")
  assert(msg.useLucky == nil or type(msg.useLucky) == "boolean", "幸运符选项无效")
  local attempts = count // unitCost
  local costs = {[id] = count}
  local probability = assert(seal.pro, "印章成功率配置缺失")
  addCosts(costs, seal.cost, attempts)
  if msg.useLucky then
    addCosts(costs, seal.cost_lucky, attempts)
    probability = probability + assert(seal.add_pro, "印章幸运符概率配置缺失")
  end
  checkCosts(profile, costs, timestamp)
  if probability < FULL_PROBABILITY then
    return unavailable("成功率低于100%，合成抽样待核对")
  end
  local row = findWear(profile, seal.job)
  for _, worn in ipairs(row and row.sealIds or {}) do
    if worn == id and not hasItems(profile, id, costs[id] + 1, timestamp) then
      return unavailable("最后一枚已佩戴印章的消耗规则待核对")
    end
  end
  return {costs = costs, output = seal.next_seal_id, count = attempts}
end

local function configKey(job, value, tableName)
  if value >= 1000 then return nil end
  return config(job.seal_big_id * 1000 + value, tableName)
end

local function growthPlan(profile, msg, timestamp, field)
  local job = jobConfig(msg.job)
  local row = assert(findWear(profile, msg.job), "存档缺少印章职业行")
  local level, quality, amplify = row.bigSealLevel, row.bigSealQuality, row.bigSealAddUpLevel
  assert(int32(level, 0) and int32(quality, 0) and int32(amplify, 0), "大印章成长记录无效")
  if field == "bigSealLevel" then
    assert(int32(msg.toLevel, 1) and msg.toLevel > level, "大印章目标等级无效")
  end
  local levelConfig = configKey(job, level, "BaseSealBigLevelUp")
  local qualityConfig = configKey(job, quality, "BaseSealBigQualityUp")
  local amplifyConfig = configKey(job, amplify, "BaseSealBigAddUp")
  assert(levelConfig and qualityConfig and amplifyConfig and level <= qualityConfig.level_max, "大印章成长记录无效")
  if quality > 0 then
    local previous = configKey(job, quality - 1, "BaseSealBigQualityUp")
    assert(previous and level >= previous.level_max, "大印章等级低于当前品质的突破下限")
  end
  if level == 0 then
    return unavailable("大印章首次成长的开启条件和初值待核对")
  end
  local costs, target = {}, nil
  if field == "bigSealLevel" then
    target = msg.toLevel
    assert(target <= qualityConfig.level_max and configKey(job, target, "BaseSealBigLevelUp"), "大印章等级超出当前突破上限")
    for value = level, target - 1 do
      local step = assert(configKey(job, value, "BaseSealBigLevelUp"), "大印章升级配置缺失")
      addCosts(costs, step.cost, 1)
    end
  elseif field == "bigSealQuality" then
    target = quality + 1
    assert(level == qualityConfig.level_max, "大印章尚未达到突破等级")
    assert(configKey(job, target, "BaseSealBigQualityUp"), "大印章突破已达上限")
    addCosts(costs, qualityConfig.cost, 1)
  else
    if amplify == 0 then
      return unavailable("大印章首次增幅的开启条件和初值待核对")
    end
    target = amplify + 1
    assert(configKey(job, target, "BaseSealBigAddUp"), "大印章增幅已达上限")
    assert(level >= amplifyConfig.level_condition, "大印章等级未达到增幅条件")
    addCosts(costs, amplifyConfig.cost, 1)
  end
  checkCosts(profile, costs, timestamp)
  return {costs = costs, field = field, value = target}
end

function M.new(store, session)
  assert(type(store) == "table" and type(store.load) == "function" and type(store.save) == "function"
    and type(store.settle_once) == "function", "OfflineSeals 需要事务存档")
  assert(integer(session) and integer(session) > 0, "OfflineSeals 需要有效会话编号")
  local seals = {handlers = {}}

  function seals.initialize_profile()
    local profile = store.load()
    local _, changed = completeWearRows(profile)
    if changed then store.save(profile) end
    return profile
  end

  local function transaction(name, apply, plan)
    return function(msg, head)
      local sequence = type(head) == "table" and integer(head.sequence)
      assert(sequence and sequence >= 0, "印章请求缺少有效消息序号")
      local key = string.format("seal:%s:%d:%d", name, integer(session), sequence)
      local timestamp = os.time()
      local profile = store.load()
      local receipt = (profile.processed_transactions or {})[key]
      if receipt then return receipt.result end
      assert(type(msg) == "table", "印章请求为空")
      local prepared = plan and plan(profile, msg, timestamp)
      if prepared and prepared._offlineDisabledReason then return prepared end
      local _, result = store.settle_once(key, function(current)
        return apply(current, msg, timestamp, prepared)
      end)
      return result
    end
  end

  seals.handlers.GetSealWearInfoReq = function()
    local rows = completeWearRows(store.load())
    return {wearInfos = rows}
  end
  seals.handlers.WearSealReq = transaction("WearSealReq", replaceWorn)
  seals.handlers.TakeoffSealReq = transaction("TakeoffSealReq", removeWorn)
  seals.handlers.CompositeSealReq = transaction("CompositeSealReq", function(profile, _msg, timestamp, plan)
    -- Allocate before spending so a consumed stack's UID is never assigned to the reward.
    local uid = grantSeal(profile, plan.output, plan.count, timestamp)
    takeCosts(profile, plan.costs, timestamp)
    return {gainItems = {{tupleType = ITEM_TUPLE, itemId = plan.output, count = plan.count, uid = uid}}}
  end, compositePlan)

  local function grow(name, field)
    return transaction(name, function(profile, msg, timestamp, plan)
      takeCosts(profile, plan.costs, timestamp)
      local row = assert(findWear(profile, msg.job), "存档缺少印章职业行")
      row[plan.field] = plan.value
      profile.sealWearDirty = true
      return {info = row}
    end, function(profile, msg, timestamp)
      return growthPlan(profile, msg, timestamp, field)
    end)
  end

  seals.handlers.SealBigLevelupReq = grow("SealBigLevelupReq", "bigSealLevel")
  seals.handlers.SealBigQualityUpReq = grow("SealBigQualityUpReq", "bigSealQuality")
  seals.handlers.SealBigAddUpReq = grow("SealBigAddUpReq", "bigSealAddUpLevel")

  local wearResponseFields = {
    WearSealReq = "wearInfo",
    TakeoffSealReq = "wearInfo",
    SealBigLevelupReq = "info",
    SealBigQualityUpReq = "info",
    SealBigAddUpReq = "info",
  }
  function seals.delivery_reader(name, response)
    if name == "GetSealWearInfoReq" then return seals.handlers.GetSealWearInfoReq end
    local field = wearResponseFields[name]
    if not field then return end
    -- SealService replaces the complete row. Read it at dispatch, leaving the transaction receipt intact.
    local job = response[field].job
    return function()
      return {[field] = assert(findWear(store.load(), job), "存档缺少已结算的印章职业行")}
    end
  end

  return seals
end

return M
