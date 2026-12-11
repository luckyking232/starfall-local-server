local bag = require("OfflineBag")
local M = {}

local FIRST_GROWTH = 24040101
local FIRST_STORY_EVENT = 85010001
local OPAL = 21000001
local INT32_MAX = 2147483647
local UINT32_MAX = 4294967295
local SAFE_FLOAT_INTEGER = 9007199254740991

local function refuse(reason)
  error({_offlineDisabledReason = reason}, 0)
end

local function unchanged(result)
  error({unchanged = result}, 0)
end

local function copyReceipt(receipt)
  local result = {}
  for field, value in pairs(receipt) do
    result[field] = type(value) == "table" and copyReceipt(value) or value
  end
  return result
end

local function integer(value, minimum, maximum)
  local number = type(value) == "number" and math.tointeger(value)
  if number and number >= minimum and number <= maximum then return number end
end

local function identity(value)
  if type(value) == "string" and value:match("^%d+$") then
    value = tonumber(value)
    if math.type(value) ~= "integer" then return end
  end
  if math.type(value) == "float" and value > SAFE_FLOAT_INTEGER then return end
  return integer(value, 0, math.maxinteger)
end

local function belongsTo(value, owner)
  if value == nil then return true end
  local uid = identity(value)
  return uid == 0 or uid == owner
end

local function config(id, name)
  return TableData.GetConfig(id, name, true)
end

local function ownedCard(profile, id, owner)
  for _, card in ipairs(profile.cardList or {}) do
    if card.cardId == id and belongsTo(card.uin, owner) then return card end
  end
  refuse("成员未持有或归属无效")
end

local function activate(profile, msg, owner)
  local id = integer(msg.handBookGrowId == nil and 0 or msg.handBookGrowId, 0, INT32_MAX)
  if not id then refuse("图鉴成长节点无效") end
  if id == 0 then refuse("图鉴全激活跨组及末尾待核对，暂挂") end
  local current = profile.actor.activeHandBookGrowId
  current = integer(current == nil and 0 or current, 0, INT32_MAX)
  if not current then refuse("存档图鉴成长节点无效") end

  local previous, nextId, spent = 0, FIRST_GROWTH, 0
  while previous ~= current do
    local row = nextId and config(nextId, "BaseCardHandBookGrow")
    local cost = row and integer(row.star_cost, 1, INT32_MAX)
    if not cost or row.id ~= nextId or (row.pre or 0) ~= previous or nextId > current then
      refuse("存档图鉴成长配置链无效")
    end
    previous, nextId, spent = nextId, integer(row.next, nextId + 1, INT32_MAX), spent + cost
  end
  if id ~= nextId then refuse("仅可激活图鉴的下一节点") end
  local row = config(id, "BaseCardHandBookGrow")
  local cost = row and integer(row.star_cost, 1, INT32_MAX)
  if not cost or row.id ~= id or (row.pre or 0) ~= current then refuse("图鉴成长配置链无效") end

  local stars = 0
  for _, card in ipairs(profile.cardList or {}) do
    local grade = integer(card.grade == nil and 0 or card.grade, 0, INT32_MAX)
    if not grade or not belongsTo(card.uin, owner) then refuse("存档觉醒星或成员归属无效") end
    stars = stars + grade
  end
  if stars - spent < cost then refuse("图鉴可用觉醒星不足") end
  profile.actor.activeHandBookGrowId = id
  return {info = profile.actor}
end

local function claim(profile, msg, owner, now)
  if next(msg) then refuse("图鉴奖励请求不应携带参数") end
  local cards, rewards = {}, {}
  for _, card in ipairs(profile.cardList or {}) do
    if card.handBookReward ~= true then
      local row = config(card.cardId, "BaseCardHandBook")
      local uid = identity(card.cardUid)
      if (card.handBookReward ~= nil and card.handBookReward ~= false) or not uid or uid == 0
          or not belongsTo(card.uin, owner) or not row or row.id ~= card.cardId or row.show_type ~= 1
          or (row.show_time and now < row.show_time) then
        refuse("成员开放或归属待核对，整笔暂挂")
      end
      local entries = row.first_reward
      local reward = type(entries) == "table" and next(entries) == 1 and next(entries, 1) == nil
        and bag.parse_permanent_item_reward(entries[1], 1, "图鉴奖励")
      if not reward or reward.itemId ~= OPAL then refuse("成员图鉴奖项未核对，本次整笔暂挂") end
      cards[#cards + 1], rewards[#rewards + 1] = card, reward
    end
  end
  if #cards == 0 then unchanged({_offlineDisabledReason = "没有可领取的成员图鉴奖励"}) end
  for index, reward in ipairs(rewards) do
    local stack = bag.grant_permanent_item(profile, reward, now)
    reward.tupleType, reward.uid = 1, identity(stack.itemUid)
    assert(reward.uid and reward.uid > 0, "图鉴奖励物品 UID 无效")
    cards[index].handBookReward = true
  end
  profile.cardsDirty, profile.itemsDirty = true, true
  return {rewards = rewards}
end

local function focus(profile, msg, owner)
  local id = integer(msg.cardId, 0, INT32_MAX)
  local wanted = msg.focus
  if not id or type(wanted) ~= "boolean" or (id == 0 and wanted) then
    refuse("成员关注参数无效")
  end
  local result = {cardId = id, focus = wanted}
  if id == 0 then
    local changed = false
    for _, card in ipairs(profile.cardList or {}) do
      if not belongsTo(card.uin, owner) then refuse("成员归属无效") end
      if card.focus == true then
        card.focus, changed = false, true
      end
    end
    if not changed then unchanged(result) end
  else
    local card = ownedCard(profile, id, owner)
    if (card.focus == true) == wanted then unchanged(result) end
    card.focus = wanted
  end
  profile.cardsDirty = true
  return result
end

local function array(value)
  if value == nil then return {} end
  if type(value) ~= "table" then refuse("成员事迹列表格式无效") end
  local length, count = #value, 0
  for key in pairs(value) do
    if not integer(key, 1, length) then refuse("成员事迹列表格式无效") end
    count = count + 1
  end
  if count ~= length then refuse("成员事迹列表格式无效") end
  return value
end

local function ownsFashion(owned, id)
  return owned and (owned[id] or owned[tostring(id)])
end

local function canReport(profile, card, base, id)
  if not base then return false end
  if id >= FIRST_STORY_EVENT and id <= FIRST_STORY_EVENT + 3 then
    local tier = id - FIRST_STORY_EVENT
    if (card.quality or 0) < tier then return false end
    for _, entry in ipairs(base.story_ids or {}) do
      local word, unlock = entry:match("^(%d+):(%d+)")
      if tonumber(unlock) == tier then
        local text = T(tonumber(word))
        if text ~= nil and text ~= "" and text ~= " " then return true end
      end
    end
    return false
  end
  local fashion = config(id, "BaseFashion")
  if fashion and fashion.card_id == card.cardId then
    return id == base.fashion_id or ownsFashion(card.ownFashionIds, id)
  end
  for _, soundId in ipairs(base.sound_ids or {}) do
    if soundId == id then
      local sound = config(id, "BaseCardSound")
      if not sound or (not sound.quality_level and not sound.grade_level and not sound.grade_fashion) then
        return false
      end
      return (not sound.quality_level or (card.quality or 0) >= sound.quality_level)
        and (not sound.grade_level or (card.grade or 0) >= sound.grade_level)
        and (not sound.grade_fashion or ownsFashion(profile.ownFashions, sound.grade_fashion))
    end
  end
  return false
end

local function withCallbackMethod(target, name, replace, callback, reply)
  local original = target[name]
  target[name] = replace(original)
  local ok, failure = pcall(callback, reply)
  target[name] = original
  if not ok then error(failure, 0) end
end

local function reportEvents(profile, msg, owner)
  local rows = array(msg.infos)
  if #rows == 0 then unchanged({}) end
  local existing, known = {}, {}
  for _, row in ipairs(profile.infos or {}) do
    if belongsTo(row.uin, owner) then
      existing[row.cardId] = existing[row.cardId] or row
      local ids = known[row.cardId] or {}
      known[row.cardId] = ids
      for _, id in ipairs(row.eventIds or {}) do ids[id] = true end
    end
  end
  local changed = false
  for _, row in ipairs(rows) do
    if type(row) ~= "table" or not belongsTo(row.uin, owner) then refuse("成员事迹账号归属无效") end
    local cardId = integer(row.cardId, 1, INT32_MAX)
    if not cardId then refuse("成员事迹角色 ID 无效") end
    local card = ownedCard(profile, cardId, owner)
    local base = config(cardId, "BaseCard")
    for _, value in ipairs(array(row.eventIds)) do
      local id = integer(value, 1, INT32_MAX)
      if not id then refuse("成员事迹事件 ID 无效") end
      if not canReport(profile, card, base, id) then
        refuse("成员事迹尚未确认可上报，本次整批暂挂")
      end
      local ids = known[cardId] or {}
      known[cardId] = ids
      if not ids[id] then
        local record = existing[cardId]
        if not record then
          record = {cardId = cardId, uin = owner, eventIds = {}}
          existing[cardId] = record
          profile.infos = profile.infos or {}
          table.insert(profile.infos, record)
        end
        record.eventIds = record.eventIds or {}
        if record.uin == nil or identity(record.uin) == 0 then record.uin = owner end
        table.insert(record.eventIds, id)
        ids[id], changed = true, true
      end
    end
  end
  if not changed then unchanged({}) end
  profile.storyEventsDirty = true
  return {}
end

function M.new(store, session, clock)
  session = assert(integer(session, 1, math.maxinteger), "成员图鉴会话无效")
  local now = clock or os.time
  local collection = {handlers = {}}
  local noChangeReceipts = {}

  local function settle(request, msg, head, mutate)
    local sequence = assert(integer(type(head) == "table" and head.sequence, 0, UINT32_MAX), "成员图鉴请求序号无效")
    local key = "cardCollection:" .. request .. ":" .. session .. ":" .. sequence
    local ok, applied, result = pcall(store.settle_once, key, function(profile)
      -- The store checks persisted receipts before invoking this function.
      if noChangeReceipts[key] then unchanged(noChangeReceipts[key]) end
      if type(msg) ~= "table" then refuse("成员图鉴请求格式无效") end
      local owner = identity(profile.actor.uin)
      if not owner or owner == 0 then refuse("本地账号归属无效") end
      return mutate(profile, msg, owner, now())
    end)
    if ok then return result, applied end
    if type(applied) == "table" then
      if applied._offlineDisabledReason then return applied end
      if applied.unchanged then
        noChangeReceipts[key] = applied.unchanged
        return copyReceipt(applied.unchanged), false
      end
    end
    error(applied, 0)
  end

  collection.handlers.ActivateHandBookGrowReq = function(msg, head)
    return settle("ActivateHandBookGrowReq", msg, head, activate)
  end

  collection.handlers.FetchHandBookRewardReq = function(msg, head)
    return settle("FetchHandBookRewardReq", msg, head, claim)
  end

  collection.handlers.SetCardFocusReq = function(msg, head)
    return settle("SetCardFocusReq", msg, head, focus)
  end

  collection.handlers.ClickCardStoryEventReportReq = function(msg, head)
    return settle("ClickCardStoryEventReportReq", msg, head, reportEvents)
  end

  function collection.delivery_reader(request)
    if request == "ActivateHandBookGrowReq" then
      return function() return {info = store.load().actor} end
    end
  end

  local function focusCallback(msg, callback)
    local shown = CardData and CardData.GetDetailsSortData()
    local requestedId = type(msg) == "table" and msg.cardId
    local shownIndex, shownCard
    for index, card in ipairs(shown or {}) do
      if card.cardId == requestedId then
        shownIndex, shownCard = index, card
        break
      end
    end
    return function(reply)
      local byId, anyFocused = {}, false
      local profile = store.load()
      local owner = identity(profile.actor.uin)
      for _, card in ipairs(profile.cardList or {}) do
        if belongsTo(card.uin, owner) then
          byId[card.cardId] = card
          anyFocused = anyFocused or card.focus == true
        end
      end
      local currentList = CardData and CardData.GetDetailsSortData()
      local cache = ActorData.GetCardList()
      local desired = byId[reply.cardId]
      local current = desired and CardData.GetCardDataById(reply.cardId)
      local stillShowing = shown ~= nil and currentList == shown
      local needsToggle = current and current == shownCard and shown[shownIndex] == shownCard
        and (desired.focus == true) == reply.focus and (current.focus == true) ~= reply.focus
      local repaint = false
      -- The original callback toggles the row at a captured index. Run it
      -- only while that row still needs the confirmed change.
      if callback then
        if stillShowing and needsToggle then
          withCallbackMethod(_G, "ChangeUIController", function(change)
            return function(widget, controller, index)
              if controller == "c2" then
                -- CollectSign -> CardTips -> virtual item, whose render assigns gameObjectName.
                local tips = widget and widget.parent
                local item = tips and tips.parent
                if not item or tonumber(item.gameObjectName) ~= reply.cardId then
                  repaint = true
                  return
                end
              end
              return change(widget, controller, index)
            end
          end, callback, reply)
        elseif not shown or (stillShowing and reply.cardId == 0 and not anyFocused) then
          callback(reply)
        end
      end
      local changed = false
      local function sync(rows)
        for _, card in ipairs(rows or {}) do
          local saved = byId[card.cardId]
          local uid = identity(card.cardUid)
          if saved and uid and identity(saved.cardUid) == uid
              and (card.focus == true) ~= (saved.focus == true) then
            card.focus, changed = saved.focus == true, true
          end
        end
      end
      sync(cache)
      sync(currentList)
      local window = package.loaded.CardListWindow
      if (changed or repaint) and currentList and window and UIMgr:IsWindowOpen(WinResConfig.CardListWindow.name) then
        window.RefreshUI()
      end
    end
  end

  local function rewardCallback(callback)
    local captured = ActorData.GetCardList()
    local originalRows = {}
    for index, card in ipairs(captured) do originalRows[index] = card end
    return function(reply)
      local claimed = {}
      for _, card in ipairs(store.load().cardList or {}) do
        local uid = identity(card.cardUid)
        if uid then claimed[uid] = card.handBookReward == true end
      end
      local function sync(rows)
        for _, card in ipairs(rows) do
          local state = claimed[identity(card.cardUid)]
          if state ~= nil then card.handBookReward = state end
        end
      end
      withCallbackMethod(ActorData, "UpdateCard", function(update)
        return function(data)
          if data.addCardList ~= captured then return update(data) end
          -- The original callback marks its entire list before UpdateCard.
          -- Its renderer also keeps rows replaced in that list during the wait.
          local current = ActorData.GetCardList()
          sync(originalRows)
          if current ~= captured then sync(captured) end
          sync(current)
          update({addCardList = current, syncKey = ActorData.GetCardSyncKey()})
        end
      end, callback, reply)
    end
  end

  function collection.client_callback(request, msg, callback)
    if request == "SetCardFocusReq" then return focusCallback(msg, callback) end
    if request == "FetchHandBookRewardReq" and callback then return rewardCallback(callback) end
    if request ~= "ClickCardStoryEventReportReq" or not callback then return callback end
    return function(reply)
      -- ClearAllNew passes eventIds as one argument; keep the original
      -- red-dot callback and normalize its cached updates before it runs.
      withCallbackMethod(CardMgr, "UpdateOneClickedEventId", function(update)
        return function(cardId, ids)
          if type(ids) ~= "table" then return update(cardId, ids) end
          for _, id in ipairs(ids) do update(cardId, id) end
        end
      end, callback, reply)
    end
  end

  return collection
end

return M
