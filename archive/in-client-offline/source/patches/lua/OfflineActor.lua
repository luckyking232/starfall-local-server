local M = {}
local decodeJson = require("OfflineJson").decode

local INT32_MAX = 2147483647
local UINT32_MAX = 4294967295
local SETTINGS_OPS = {[3] = true, [4] = true, [5] = true, [7] = true, [8] = true,
  [9] = true, [10] = true, [11] = true, [12] = true}
local MONTH_DAYS = {31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}
local RENAME_MAX_LENGTH = 8 -- Original rename window's NameTxt.maxLength.

local function integer(value, minimum, maximum)
  return type(value) == "number" and math.tointeger(value) ~= nil and value >= minimum and value <= maximum
end

local function nonnegativeInt64(value)
  if type(value) == "string" and value:match("^%d+$") then
    value = tonumber(value)
  end
  if type(value) == "number" and value >= 0 then
    return math.tointeger(value)
  end
end

local function zeroIfMissing(value)
  if value == nil then return 0 end
  return value
end

local function config(id, name)
  return TableData.GetConfig(id, name, true)
end

local function contains(list, value)
  for _, entry in ipairs(list or {}) do
    if entry == value then return true end
  end
  return false
end

local function ownsCard(profile, id)
  for _, card in ipairs(profile.cardList or {}) do
    if card.cardId == id then return true end
  end
  return false
end

local function ownsFashionId(owned, id)
  return owned and (owned[id] ~= nil or owned[tostring(id)] ~= nil)
end

local function ownsFashion(profile, id, memberPortrait)
  if not config(id, "BaseFashion") then return false end
  if not memberPortrait and ownsFashionId(profile.ownFashions, id) then return true end
  for _, card in ipairs(profile.cardList or {}) do
    if not memberPortrait and card.fashionId == id then return true end
    local cardConfig = config(card.cardId, "BaseCard")
    if cardConfig then
      if cardConfig.fashion_id == id then return true end
      if ownsFashionId(card.ownFashionIds, id)
          and (not memberPortrait or not contains(cardConfig.fashion_ids, id)) then
        return true
      end
      for quality = 0, math.min(card.quality or 0, 3) do
        local promotion = config(card.cardId * 1000 + quality, "BaseCardQualityUp")
        if promotion and promotion.unlock_fashion_id == id then return true end
      end
    end
  end
  return false
end

local function displayList(list, maximum, owns)
  if list == nil then return {} end
  assert(type(list) == "table" and #list <= maximum, "展示列表长度无效")
  local seen, selected, count = {}, {}, 0
  for index, id in pairs(list) do
    assert(integer(index, 1, #list), "展示列表必须连续")
    assert(integer(id, 1, INT32_MAX) and not seen[id] and owns(id), "展示项重复或未拥有")
    selected[index], seen[id] = id, true
    count = count + 1
  end
  assert(count == #list, "展示列表必须连续")
  return selected
end

local function usableItem(item, id, timestamp)
  return item.itemId == id and (item.count or 0) > 0
    and ((item.expireStamp or 0) == 0 or item.expireStamp > timestamp)
end

local function findOwnedItem(profile, id, uid, itemType, timestamp)
  local row = config(id, "BaseItem")
  if not row or row.type ~= itemType then return nil end
  for _, item in ipairs(profile.items or {}) do
    if usableItem(item, id, timestamp) and (uid == 0 or nonnegativeInt64(item.itemUid) == uid) then
      return item, row
    end
  end
end

local function setHead(profile, requested)
  assert(type(requested) == "table", "缺少头像资料")
  local fashionId, headId = zeroIfMissing(requested.fashionId), zeroIfMissing(requested.headId)
  local rectId = zeroIfMissing(requested.headRectId)
  local rectUid = nonnegativeInt64(zeroIfMissing(requested.headRectItemUid))
  assert(integer(fashionId, 0, INT32_MAX) and integer(headId, 0, INT32_MAX)
    and integer(rectId, 0, INT32_MAX) and rectUid and (rectId > 0 or rectUid == 0)
    and (fashionId == 0 or headId == 0), "头像资料无效")

  local current = profile.actor.actorHead or {}
  local timestamp = os.time()
  if fashionId > 0 then
    assert(ownsFashion(profile, fashionId, true), "角色头像尚未解锁")
  elseif headId > 0 then
    assert(findOwnedItem(profile, headId, 0, ProtoEnum.ITEM_TYPE.HEAD_ITEM, timestamp), "未拥有有效的头像物品")
  end

  local head = {fashionId = fashionId, headId = headId, headRectId = 0,
    headRectItemUid = 0, headRectStamp = 0, headRectExtra = 0}
  if rectId > 0 then
    local carried = rectId == current.headRectId and rectUid == nonnegativeInt64(current.headRectItemUid or 0)
    local item, row = findOwnedItem(profile, rectId, rectUid, ProtoEnum.ITEM_TYPE.HEAD_RECT_ITEM, timestamp)
    local previousExpiry = current.headRectStamp or 0
    local expired = carried and previousExpiry > 0 and previousExpiry <= timestamp
    assert(carried or item, "未拥有有效的头像框")
    -- Changing a portrait carries the previous frame in the request. Drop it if it is no longer valid.
    if item and not expired then
      local uid = nonnegativeInt64(item.itemUid)
      assert(uid and uid > 0, "头像框物品缺少有效 UID")
      head.headRectId = rectId
      head.headRectItemUid = uid
      head.headRectStamp = item.expireStamp or 0
      if carried then
        if previousExpiry > 0 and (head.headRectStamp == 0 or previousExpiry < head.headRectStamp) then
          head.headRectStamp = previousExpiry
        end
        head.headRectExtra = current.headRectExtra or 0
      elseif row.effect_value == "1" then
        assert(integer(item.count, 1, INT32_MAX), "头像框排名无效")
        head.headRectExtra = item.count
      end
    end
  end
  profile.actor.actorHead = head
  return {head = head}
end

local function guideIncludesStep(process, step)
  for index = 1, 10 do
    local steps = process["step" .. index]
    if type(steps) == "table" and (contains(steps, step)
        or contains(process["step" .. index .. "_"], step) or process["key" .. index] == step) then
      return true
    end
  end
  return false
end

local function finishGuide(profile, guideId, step)
  assert(integer(guideId, 1, INT32_MAX) and integer(step, 1, INT32_MAX), "引导 ID 无效")
  local process = config(guideId, "BaseGuideProcess")
  assert(process and config(step, "BaseGuideStep") and guideIncludesStep(process, step), "引导没有该步骤")
  profile.finishedGuides = profile.finishedGuides or {}
  local info
  for _, candidate in ipairs(profile.finishedGuides) do
    if candidate.guideId == guideId then
      info = candidate
      break
    end
  end
  if not info then
    info = {uin = profile.actor.uin, guideId = guideId, steps = {}, stamp = os.time()}
    table.insert(profile.finishedGuides, info)
  end
  info.steps = info.steps or {}
  if not contains(info.steps, step) then
    table.insert(info.steps, step)
    profile.guideDirty = true
  end
  return {guideId = guideId, step = step}
end

local function payRenameCost(profile)
  local fixed = config(70010010, "BaseFixed")
  local itemType, id, amount
  if fixed and type(fixed.array_value) == "string" then
    itemType, id, amount = fixed.array_value:match("^(%d+):(%d+):(%d+)$")
  end
  id, amount = tonumber(id), tonumber(amount)
  local itemConfig = id and config(id, "BaseItem")
  assert(itemType == "1" and itemConfig and itemConfig.type == 1 and amount and amount > 0, "缺少改名消耗配置")
  local timestamp = os.time()
  for _, item in ipairs(profile.items or {}) do
    if usableItem(item, id, timestamp) then
      local consumed = math.min(item.count, amount)
      item.count = item.count - consumed
      amount = amount - consumed
      if amount == 0 then
        profile.itemsDirty = true
        return
      end
    end
  end
  error("改名所需资源不足")
end

local function rename(profile, name)
  assert(type(name) == "string", "缺少名称")
  name = name:gsub(" ", ""):gsub("\227\128\128", "")
  local length = utf8.len(name)
  assert(length and length >= 2 and length <= RENAME_MAX_LENGTH and not name:find("%c"), "名称格式无效")
  if SensitiveWordsUtil and SensitiveWordsUtil.IsContainBlockedWord then
    assert(not SensitiveWordsUtil.IsContainBlockedWord(name), "名称包含屏蔽词")
  end
  local actor = profile.actor
  local count = actor.changeNameCount or 0
  assert(integer(count, 0, INT32_MAX - 1) and name ~= actor.name, "改名资料无效")
  if count > 0 then payRenameCost(profile) end
  actor.name = name
  actor.changeNameCount = count + 1
  return {actor = actor}
end

function M.new(store, session)
  assert(type(store.settle_once) == "function", "账号事务需要持久存档")
  assert(integer(session, 1, math.maxinteger), "账号事务会话无效")
  session = math.tointeger(session)
  local actor = {handlers = {}}

  local function transaction(request, mutate)
    return function(msg, head)
      local sequence = type(head) == "table" and head.sequence
      assert(integer(sequence, 0, UINT32_MAX), "账号事务缺少有效序列号")
      local key = "actor:" .. request .. ":" .. session .. ":" .. math.tointeger(sequence)
      local _, result = store.settle_once(key, function(profile)
        assert(type(msg) == "table", "账号事务参数无效")
        return mutate(profile, msg)
      end)
      return result
    end
  end

  actor.handlers.SaveSettingsReq = transaction("SaveSettingsReq", function(profile, msg)
    local settings = msg.settings
    assert(type(settings) == "string" and settings:match("^%s*{"), "设置必须是 JSON 对象")
    for _, value in pairs(decodeJson(settings)) do
      assert(type(value) == "number" or type(value) == "string" or type(value) == "boolean", "设置值无效")
    end
    local opType, value = msg.opType, msg.value
    if opType == nil or opType == 0 then
      assert(value == nil or value == "", "未指定设置类型")
    else
      assert(SETTINGS_OPS[opType] and (value == "0" or value == "1"), "设置类型或值无效")
    end
    profile.settings = settings
    return {}
  end)

  actor.handlers.SetProfileDisplayCardsReq = transaction("SetProfileDisplayCardsReq", function(profile, msg)
    local cards = displayList(msg.cardIds, 3, function(id) return ownsCard(profile, id) end)
    profile.selfDetail = profile.selfDetail or {}
    profile.selfDetail.displayCards = cards
    profile.selfDetailDirty = true
    return {}
  end)

  actor.handlers.SetProfileShowResourceReq = transaction("SetProfileShowResourceReq", function(profile, msg)
    assert(type(msg.hideResource) == "boolean", "物资展示状态无效")
    profile.selfDetail = profile.selfDetail or {}
    profile.selfDetail.hideResource = msg.hideResource
    profile.selfDetailDirty = true
    return {}
  end)

  actor.handlers.SetBirthdayReq = transaction("SetBirthdayReq", function(profile, msg)
    local date = msg.birthday
    assert(integer(date, 101, 1231), "生日格式无效")
    local month, day = date // 100, date % 100
    assert(integer(day, 1, MONTH_DAYS[month]), "生日日期无效")
    assert((profile.actor.birthday or 0) == 0, "生日已经设置")
    profile.actor.birthday = date
    return {actor = profile.actor}
  end)

  actor.handlers.SetCardFashionShowReq = transaction("SetCardFashionShowReq", function(profile, msg)
    local list = displayList(msg.showFashionIds, 5, function(id) return ownsFashion(profile, id, false) end)
    profile.actor.showFashionIds = list
    if (profile.actor.showFashionIndex or 0) >= #list then
      profile.actor.showFashionIndex = 0
    end
    return {actor = profile.actor}
  end)

  actor.handlers.ChangeFaceReq = transaction("ChangeFaceReq", function(profile, msg)
    local id = msg.faceId
    assert(integer(id, 1, INT32_MAX) and ownsFashion(profile, id, false), "旧式头像未拥有")
    profile.actor.faceId = id
    return {faceId = id}
  end)

  actor.handlers.ChangeHeadReq = transaction("ChangeHeadReq", function(profile, msg)
    return setHead(profile, msg.head)
  end)

  actor.handlers.FinishGuideReq = transaction("FinishGuideReq", function(profile, msg)
    return finishGuide(profile, msg.guideId, msg.step)
  end)

  local settleItemSync = transaction("SyncItemsReq", function(profile, msg)
    local previous = nonnegativeInt64(zeroIfMissing(msg.syncKey))
    assert(previous, "物品同步键无效")
    local key = math.max((profile.itemSyncKey or 0) + 1, store.revision() + 1)
    if key == previous then key = key + 1 end
    profile.itemSyncKey = key
    return {lastSyncKey = previous}
  end)

  actor.handlers.SyncItemsReq = function(msg, head)
    local receipt = settleItemSync(msg, head)
    local profile = store.load()
    local items = profile.items or {}
    local present, deleted = {}, {}
    for _, item in ipairs(items) do
      local uid = nonnegativeInt64(item.itemUid)
      if uid then present[uid] = true end
    end
    -- The client applies a delta to its live item cache, even for a client-requested sync.
    for _, item in ipairs(ActorData.GetItems() or {}) do
      local uid = nonnegativeInt64(item.itemUid)
      if uid and not present[uid] then
        table.insert(deleted, uid)
      end
    end
    return {items = items, delItemUidLst = deleted, syncKey = profile.itemSyncKey,
      cliReq = true, lastSyncKey = receipt.lastSyncKey}
  end

  actor.handlers.ChangeNameReq = transaction("ChangeNameReq", function(profile, msg)
    return rename(profile, msg.name)
  end)

  return actor
end

return M
