local M = {}
local uin = 9007199254741011
local sourceUid = 9007199254741090
local cardUid = 9007199254742017
local primaryPath = "/mem/StarfallOffline/archive/profile.json"
local crystal = 21000202

local function item(offset, id, count, expiry, owner)
  return {itemUid = sourceUid + offset, itemId = id, count = count, expireStamp = expiry or 0, uin = owner or uin}
end

local function stack(items, uid)
  for _, row in ipairs(items) do
    if row.itemUid == uid then return row end
  end
end

local function assertSame(actual, expected, path)
  assert(type(actual) == type(expected), path .. " changed type")
  if type(expected) ~= "table" then
    assert(actual == expected, path .. " changed")
    return
  end
  for key, value in pairs(expected) do assertSame(actual[key], value, path .. "." .. tostring(key)) end
  for key in pairs(actual) do assert(expected[key] ~= nil, path .. " acquired " .. tostring(key)) end
end

local function noop() end

-- FairyGUI and C# render boundaries. The original Lua registers and runs the click handlers.
local function view()
  return setmetatable({Center = noop, AddChild = function(self, child) self[#self + 1] = child end,
    GetChild = function(self, key) return self[key] end}, {__index = function(self, key)
    local value
    if key == "onClick" then
      value = {Set = function(event, handler) event.click = handler end}
    else
      value = view()
    end
    self[key] = value
    return value
  end})
end

local function confirmInOriginalWindow(fragment, preview, eq)
  local ui = view()
  package.preload["Message_ItemTipsWindowByName"] = function() end
  GetMessage_ItemTipsWindowUis = function(content) return content end
  WinResConfig.ItemTipsWindow = {name = "item-choice"}
  UIMgr.CreateComponent = function() return view() end
  UIUtil.SetBtnText, UIUtil.SetText, UIUtil.ShowStarList, UIUtil.ShowElementList = noop, noop, noop, noop
  UIUtil.GetResUrl = function(url) return url end
  UIUtil.ShowCardTips = function(_, button, callback) button.onClick:Set(callback) end
  PlayUITrans, ChangeController, ChangeUIController = noop, noop, noop
  LongPressGesture = {GetLongPressGesture = function()
    local event = {Set = noop}
    return {onAction = event, onBegin = event, onEnd = event}
  end}
  SoundUtil, SOUND_EVENT_ENUM = {PlayUISfx = noop}, {}
  HEAD_ICON_TYPE_ENUM = {RECT = 1}
  EnterClampUtil = {WhetherToEnter = function() return false end}

  local confirmation
  MessageBox = {Show = function(text, button)
    eq(text:match("^%d+"), tostring(preview), "original preview uses the expected branch")
    local fragmentName = TableData.GetConfig(fragment, "BaseItem").name()
    local crystalName = TableData.GetConfig(crystal, "BaseItem").name()
    eq(text:find("@" .. fragmentName .. "@", 1, true) ~= nil, preview == 838, "preview displays the fragment only below both thresholds")
    assert(text:find("@" .. crystalName .. "@", 1, true), "preview displays the crystal reward")
    confirmation = button.touchCallback
  end}
  local window = require("ItemTipsWindow")
  window.OnInit({argTable = {sourceUid}, SetViewAsync = function(_, _, _, ready) ready(ui) end})
  ui.Main.MainModular.Popup_B_Green_Btn.onClick.click()
  eq(ui.Main.c1Ctr.selectedIndex, 3, "original source button opens the card selection")
  local lines = ui.Main.CardChangeModular.CardList
  local selected = lines[#lines].CardList
  eq(selected.numItems, 1, "only the selected owned card is in the owned group")
  local head = view()
  selected.itemRenderer(0, head)
  head.CardHeadBtn.onClick.click()
  eq(ui.Main.c1Ctr.selectedIndex, 4, "original renderer opens the selected card details")
  ui.Main.CardDetailsModular.Popup_S_Green_Btn.onClick.click()
  assert(confirmation, "original owned-card selection requires confirmation")
  confirmation()
end

local cases = {
  normal = {preview = 838},
  ["grade-limit"] = {grade = 5, preview = 836, full = true},
  ["inventory-limit"] = {preview = 837, full = true},
  ["another-card"] = {packageId = 21090301, cardId = 10000132, option = "13", preview = 838},
  ["unusable-stacks"] = {},
  ["negative-stack"] = {full = true},
  ["missing-full-rule"] = {grade = 5},
  replay = {},
}

function M.check(case, offline, flush, responses, eq)
  local input = cases[case] or {}
  local packageId, cardId, option = input.packageId or 21090005, input.cardId or 10000117, input.option or "2"
  local cardConfig = TableData.GetConfig(cardId, "BaseCard")
  local fragment, now = cardConfig.convert_item, os.time()
  eq(cardConfig.grade_max, 5, "fixture's original card threshold")
  local store, disk = offline.store, CS.System.IO.File
  local Profile, Bag = require("OfflineProfile"), require("OfflineBag")
  local profile = store.load()
  profile.actor.uin, profile.actor.level = uin, 22
  profile.items = {item(0, packageId, 1), item(1, packageId, 2), item(10, 21000004, 1)}
  if case == "inventory-limit" or case == "negative-stack" then
    table.insert(profile.items, item(8, fragment, 2))
    table.insert(profile.items, item(9, fragment, 3, now + 3600))
  else
    table.insert(profile.items, item(8, fragment, 4))
  end
  if case == "validation" then
    table.insert(profile.items, item(4, packageId, 1, now))
    table.insert(profile.items, item(5, packageId, 2, 0, uin + 1))
  elseif case == "unusable-stacks" then
    table.insert(profile.items, 4, item(4, fragment, 40, now))
    table.insert(profile.items, 4, item(5, fragment, 40, 0, uin + 1))
    table.insert(profile.items, 4, item(6, fragment, 0))
  elseif case == "negative-stack" then
    table.insert(profile.items, item(7, fragment, -40))
  end
  profile.nextItemUid = case == "transaction-failure" and math.maxinteger or sourceUid - 1
  profile.cardList = {
    {uin = uin, cardId = 10000118, cardUid = cardUid + 1, grade = 5, fashionId = 12001181},
    {uin = uin, cardId = cardId, cardUid = cardUid, grade = input.grade or 4, level = 70, quality = 1,
      fashionId = cardConfig.fashion_id, ownFashionIds = {[tostring(cardConfig.fashion_id)] = 100},
      skill2Level = {[tostring(cardConfig.normal_skill)] = 3}, gradeUpSkills = {cardConfig.special_skill},
      wearBadgeUids = {cardUid + 5}, badgeSuitIds = {40008003}, power = 12345},
  }
  profile.ownFashions = {[tostring(cardConfig.fashion_id)] = 100, ["12001181"] = 101}
  profile.badges = {{badgeUid = cardUid + 5, badgeId = 21080231, wearCardId = cardId, locked = true}}
  profile.cardsDirty, profile.cardSyncKey, profile.badgeSyncKey = true, 123, 456
  profile.nextCardUid = cardUid + 1
  profile.energyState = {lastSettleStamp = now - 2000, nextRecoverStamp = now - 1000}
  store.save(profile)
  local alternateSlot = Profile.new_store("other-card-slot")
  alternateSlot.save(profile)
  local alternatePath = "/mem/StarfallOffline/other-card-slot/profile.json"
  local initialAlternate = disk.ReadAllText(alternatePath)
  local initial = store.load()
  local before, backup, revision = disk.ReadAllText(primaryPath), disk.ReadAllText(primaryPath .. ".bak"), store.revision()
  local function unchanged()
    eq(disk.ReadAllText(primaryPath), before, "primary file unchanged")
    eq(disk.ReadAllText(primaryPath .. ".bak"), backup, "backup file unchanged")
    eq(Profile.new_store("archive").revision(), revision, "persisted revision unchanged")
  end

  ActorMgr.ShowUin = noop
  LoginData.SetSeverTime(now)
  ActorData.SaveActorData(profile.actor)
  ActorData.SaveItemData({items = profile.items, syncKey = profile.itemSyncKey})
  ActorData.SaveCardData({cardList = profile.cardList, syncKey = profile.cardSyncKey})
  CardData.SaveFashion({ownFashions = profile.ownFashions})
  local inventoryMessages = 0
  UIMgr.SendBroadcastMessage = function(_, event)
    eq(event, WindowMsgEnum.Common.E_MSG_ITEM_CHANGE, "only original inventory change is broadcast")
    inventoryMessages = inventoryMessages + 1
  end
  T = function(id, ...)
    local args = table.concat({...}, "@")
    return tostring(id) .. "@" .. args .. "@"
  end
  ProtoEnum.ITEM_TYPE = {CHOSEN_PACKAGE = 202, REGULAR_PACKAGE = 203, RANDOM_PACKAGE = 201,
    FIX_COUNT_PACKAGE = 204, PROFESSION_PACKAGE = 205, MONTH_CARD = 11, BATTLE_PASS = 12, BATTLE_PASS_SINIOR = 13}
  ProtoEnum.TUPLE_TYPE = {ITEM = 1, CARD = 2, BADGE = 3, BGM = 4, T_FASHION = 5}
  GetItemTips = require("GetItemTips")
  require("BagService")

  local function reject(uid, count, index, warning, errorText)
    FloatTipsUtil.lastText = nil
    local sequence, received = Net.msgSequence, #responses
    BagService.UseItemReq(uid, count, index, function() error("rejected choice reached the success consumer") end)
    flush()
    local reply = responses[#responses].envelope
    eq(#responses, received + 1, "rejection sends only its own response")
    eq(reply.head.retCode, warning and -1000 or -1, "choice rejection type")
    eq(next(reply.body), nil, "rejection does not return awards")
    if warning then
      assert(FloatTipsUtil.lastText and FloatTipsUtil.lastText:find(warning, 1, true),
        "specific deferred reason expected " .. warning .. ", got " .. tostring(FloatTipsUtil.lastText))
    else
      local last = offline.handlerErrors[#offline.handlerErrors]
      assert(last.error:find(errorText, 1, true), "wrong validation branch: " .. last.error)
    end
    unchanged()
    eq((Profile.new_store("archive").load().processed_transactions or {})[
      "bag:UseItemReq:" .. offline.transactionSession .. ":" .. sequence], nil, "no rejection receipt")
    eq(inventoryMessages, 0, "rejection sends no inventory change")
  end

  if case == "validation" then
    reject(sourceUid, 1, "0", nil, "选项超出范围")
    reject(sourceUid, 1, "8", nil, "选项超出范围")
    reject(sourceUid, 1, "2.5", nil, "有效的礼包选项")
    reject(sourceUid + 4, 1, option, nil, "已过期")
    reject(tostring(sourceUid + 5), 1, option, nil, "未拥有")
    reject(sourceUid + 20, 1, option, nil, "未拥有")
    reject(0, 1, option, nil, "UID无效")
    reject(sourceUid, 0, option, nil, "正整数")
    reject(sourceUid, 2, option, nil, "数量不足")
    local definition = TableData.GetConfig(packageId, "BaseItem")
    definition.useLevel = profile.actor.level + 1
    reject(sourceUid, 1, option, nil, "未达到物品使用等级")
  elseif case == "deferred" then
    reject(sourceUid, 1, "1", "首次")
    reject(sourceUid + 1, 2, option, "多份")
    local definition = TableData.GetConfig(packageId, "BaseItem")
    definition.effect_value = definition.effect_value:gsub("2:" .. cardId .. ":1", "2:" .. cardId .. ":2")
    definition.view_item[2] = "2:" .. cardId .. ":2"
    reject(sourceUid, 1, option, "多份")
    definition.effect_value = definition.effect_value:gsub("2:" .. cardId .. ":2", "2:" .. cardId .. ":1")
    definition.view_item[2] = "2:" .. cardId .. ":1"
    cardConfig.change_item = {"1:" .. fragment .. ":1", "3:21080231:1"}
    reject(sourceUid, 1, option, "实体创建与重复转换")
  elseif case == "missing-full-rule" then
    cardConfig.change_item_full = nil
    reject(sourceUid, 1, option, nil, "自选角色转换配置缺失")
  elseif case == "transaction-failure" then
    reject(sourceUid, 1, option, nil, "物品UID已到上限")
  else
    local shown, closed = 0, 0
    WinResConfig.LotteryPaintingShowWindow = {name = "card-reward"}
    OpenWindow = function(name, _, cards, _, skipResult)
      if name == WinResConfig.NetCheckWindow.name then return end
      eq(name, "card-reward", "original GetItemTips opens the card result")
      assert(skipResult, "original card-only display handles the conversion")
      eq(#cards, 1, "the original consumer receives one card drop")
      eq(cards[1].isNew, false, "the original consumer displays a duplicate")
      local conversions = GetItemTips.GetCardChangeItem(cards)
      eq(#conversions, input.full and 1 or 2, "original display sees nested ordinary rewards")
      eq(ActorData.GetItemCountByUid(sourceUid), 0, "original cache has consumed source before reward display")
      eq(ActorData.GetItemCount(crystal), input.full and 28 or 12, "original cache has crystals before reward display")
      shown = shown + 1
    end
    UIMgr.CloseWindow = function(_, name)
      eq(name, "item-choice", "original confirmation closes its own window")
      closed = closed + 1
    end
    local sequence, received = Net.msgSequence, #responses
    if input.preview then
      confirmInOriginalWindow(fragment, input.preview, eq)
    else
      BagService.UseItemReq(tostring(sourceUid), 1, option, function(msg) GetItemTips.Show(msg.items) end)
    end
    eq(offline.lastRequest.head.cmd, 1304, "original request command")
    eq(tostring(offline.lastRequest.body.itemUid), tostring(sourceUid), "original sender keeps exact source UID")
    eq(offline.lastRequest.body.count, 1, "original sender uses one source")
    eq(offline.lastRequest.body.params, option, "original sender preserves configured choice index")
    flush()
    local delivery = responses[#responses]
    eq(delivery.command, 101304, "original response command")
    eq(delivery.envelope.head.retCode, 0, "owned single-card choice settles successfully")
    eq(#responses, received + 1, "no card or fashion notifications accompany the reply")
    eq(shown, 1, "original card reward display opened once")
    eq(closed, input.preview and 1 or 0, "selection close belongs to the original UI handler")
    eq(inventoryMessages, 1, "only the normal inventory refresh is broadcast")
    local result = delivery.envelope.body
    local reopened = Profile.new_store("archive")
    local current = reopened.load()
    eq(reopened.revision(), revision + 1, "exactly one disk transaction including its receipt")
    eq(disk.ReadAllText(primaryPath .. ".bak"), before, "transaction backs up the previous primary")
    eq(disk.Exists(primaryPath .. ".tmp"), false, "no transaction temporary file remains")
    assertSame(current.cardList, initial.cardList, "stored cards, skills, outfits and wear")
    assertSame(ActorData.GetCardList(), profile.cardList, "client card rows")
    assertSame(current.ownFashions, initial.ownFashions, "stored wardrobe")
    assertSame(CardData.GetAllFashion(), profile.ownFashions, "client wardrobe")
    assertSame(current.badges, initial.badges, "stored badges")
    assertSame(current.energyState, initial.energyState, "no pre-command energy recovery")
    eq(current.cardSyncKey, initial.cardSyncKey, "stored card sync key unchanged")
    eq(ActorData.GetCardSyncKey(), initial.cardSyncKey, "original card sync key unchanged")
    eq(current.badgeSyncKey, initial.badgeSyncKey, "badge sync key unchanged")
    eq(current.cardsDirty, initial.cardsDirty, "card dirty marker untouched")
    eq(current.nextCardUid, initial.nextCardUid, "card UID counter untouched")
    eq(current.actor.uin, uin, "persisted int64 account")
    eq(stack(current.items, sourceUid), nil, "exact source consumed")
    eq(stack(current.items, sourceUid + 1).count, 2, "other source stack untouched")
    eq(#result.items, 1, "only one card reward wrapper")
    local drop = result.items[1]
    assertSame(drop.item, {tupleType = 2, itemId = cardId, count = 1, uid = cardUid}, "existing-card ItemTuple")
    eq(drop.isNew, false, "duplicate flag")
    eq(#drop.changeItem, input.full and 1 or 2, "exact conversion entry count")
    local expected = input.full and {{crystal, 28}} or {{fragment, 1}, {crystal, 12}}
    for index, wanted in ipairs(expected) do
      local reward = drop.changeItem[index]
      local row = assert(stack(current.items, reward.uid), "conversion references an actual inventory UID")
      local old = stack(initial.items, reward.uid)
      assertSame(reward, {tupleType = 1, itemId = wanted[1], count = wanted[2], uid = row.itemUid}, "ordinary conversion ItemTuple")
      eq(row.itemId, wanted[1], "stored row matches awarded item")
      eq(row.count - (old and old.count or 0), wanted[2], "stored row gained exactly the reward quantity")
      eq(row.uin, uin, "conversion belongs to the exact account")
      eq(row.expireStamp, 0, "permanent conversion row")
      assert(reward.uid ~= sourceUid, "reward may not reuse the exhausted source UID")
    end
    local usesInventoryLimit = case == "inventory-limit" or case == "negative-stack"
    eq(stack(current.items, sourceUid + 8).count, input.full and (usesInventoryLimit and 2 or 4) or 5,
      "the conversion threshold and preserved fragment balance")
    if usesInventoryLimit then
      assertSame(stack(current.items, sourceUid + 9), stack(initial.items, sourceUid + 9), "second valid fragment stack")
    end
    if case == "unusable-stacks" then
      for offset = 4, 6 do
        assertSame(stack(current.items, sourceUid + offset), stack(initial.items, sourceUid + offset), "unusable fragment stack")
      end
    elseif case == "negative-stack" then
      assertSame(stack(current.items, sourceUid + 7), stack(initial.items, sourceUid + 7), "negative fragment stack")
    end
    local key = "bag:UseItemReq:" .. offline.transactionSession .. ":" .. sequence
    assertSame(assert(current.processed_transactions[key]).result, result, "disk receipt")
    eq(disk.ReadAllText(alternatePath), initialAlternate, "the other slot has not been written")

    if case == "replay" then
      before, backup, revision = disk.ReadAllText(primaryPath), disk.ReadAllText(primaryPath .. ".bak"), reopened.revision()
      local definition = TableData.GetConfig(packageId, "BaseItem")
      local effects = definition.effect_value
      definition.effect_value = "obsolete"
      local replay = Bag.new(reopened, offline.transactionSession + 0.0, {}, function() error("replay must precede clock validation") end)
      assertSame(replay.handlers.UseItemReq(nil, {sequence = sequence + 0.0}), result,
        "persisted success survives missing source, invalid configuration and an equivalent floating sequence")
      definition.effect_value = effects
      unchanged()
      eq(disk.ReadAllText(alternatePath), initialAlternate, "replay cannot write the other slot")
      local independent = Bag.new(Profile.new_store("other-card-slot"), offline.transactionSession, {}, os.time)
      local otherResult = independent.handlers.UseItemReq({itemUid = tostring(sourceUid), count = 1, params = option},
        {sequence = sequence})
      assertSame(otherResult, result, "same request in another slot settles independently")
      local other = Profile.new_store("other-card-slot")
      eq(other.revision(), 2, "independent slot has its own commit")
      eq(stack(other.load().items, sourceUid), nil, "independent slot spent its own source")
      unchanged()

      -- A later save moves the settled receipt into the last valid backup.
      reopened.save(reopened.load())
      eq(disk.ReadAllText(primaryPath .. ".bak"), before, "backup now holds the earned reward and receipt")
      disk.WriteAllText(primaryPath, "incomplete primary fixture")
      before, backup = disk.ReadAllText(primaryPath), disk.ReadAllText(primaryPath .. ".bak")
      local recovered = Profile.new_store("archive")
      local recoveredBag = Bag.new(recovered, offline.transactionSession, {}, os.time)
      assertSame(recoveredBag.handlers.UseItemReq(nil, {sequence = sequence}), result, "backup recovery replays the receipt")
      unchanged()
    end
  end
end

return M
