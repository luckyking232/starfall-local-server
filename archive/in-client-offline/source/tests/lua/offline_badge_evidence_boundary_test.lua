local M = {}

function M.disk_io(directory)
  local function diskPath(path)
    local slot, filename = path:match("^/mem/StarfallOffline/([%w_%-]+)/([%w%.]+)$")
    assert(slot and filename, path)
    return directory .. "/" .. slot .. "_" .. filename
  end
  local file = {}
  function file.Exists(path)
    local handle = io.open(diskPath(path), "rb")
    if not handle then return false end
    handle:close()
    return true
  end
  function file.ReadAllText(path)
    local handle = assert(io.open(diskPath(path), "rb"))
    local bytes = handle:read("a")
    handle:close()
    return bytes
  end
  function file.WriteAllText(path, bytes)
    local handle = assert(io.open(diskPath(path), "wb"))
    assert(handle:write(bytes))
    assert(handle:close())
  end
  function file.Copy(from, to) file.WriteAllText(to, file.ReadAllText(from)) end
  function file.Delete(path) os.remove(diskPath(path)) end
  return {Directory = {CreateDirectory = function() end}, File = file}
end

local function assertSame(actual, expected, path)
  if type(expected) ~= "table" then
    assert(actual == expected, path .. " changed")
    return
  end
  assert(type(actual) == "table", path .. " is no longer a table")
  for key, value in pairs(expected) do assertSame(actual[key], value, path .. "." .. tostring(key)) end
  for key in pairs(actual) do assert(expected[key] ~= nil, path .. " acquired " .. tostring(key)) end
end

local cases = {
  add = {level = 1, exp = 0, materials = {[13] = 1}, warning = "随机新增"},
  raise = {level = 3, exp = 0, materials = {[14] = 1}, warning = "随机强化"},
  multilevel = {level = 0, exp = 0, materials = {[13] = 1, [14] = 1}, warning = "随机新增"},
  equal = {level = 0, exp = 60, materials = {[12] = 1}, warning = "经验正好达到升级门槛"},
  ["equal-after-level"] = {level = 0, exp = 65, materials = {[11] = 2, [13] = 1}, warning = "经验正好达到升级门槛"},
  experience = {level = 0, exp = 0, materials = {[12] = 1}, gained = 300, newLevel = 0, newExp = 300},
  deterministic = {level = 0, exp = 0, materials = {[11] = 1, [12] = 1}, gained = 400, newLevel = 1, newExp = 40},
  materials = {level = 1, exp = 0, materials = {[13] = 4}},
  ["legacy-replay"] = {level = 2, exp = 95, materials = {[14] = 2}},
}

function M.check(case, offline, flush, responses, eq)
  local input = assert(cases[case])
  local store, uin = offline.store, offline.store.load().actor.uin
  local primaryPath = "/mem/StarfallOffline/archive/profile.json"
  local disk = CS.System.IO.File
  local function readPrimary() return disk.ReadAllText(primaryPath) end
  local function item(uid, id, count)
    return {itemUid = uid, uin = uin, itemId = id, count = count, expireStamp = 0}
  end
  local badge = {uin = uin, badgeUid = 61, badgeId = 21080231, level = input.level, exp = input.exp,
    mainAttribute = 40005401, viceAttributes = {40005503, 40005502, 40005504},
    attributeLevels = {["40005401"] = input.level, ["40005503"] = 1, ["40005502"] = 0, ["40005504"] = 2},
    wearCardId = 10000117, locked = true, isNew = true, costGold = 75,
    resetViceAttributeLevels = {["40005506"] = 2}}
  if input.level >= 2 then
    badge.viceAttributes[4] = 40005508
    badge.attributeLevels["40005508"] = 3
  end
  local card = {uin = uin, cardUid = 71, cardId = 10000117, level = 1, quality = 0, grade = 0,
    skill2Level = {}, wearBadgeUids = {61}, badgeSuitIds = {}, badgeId2Levels = {[21080231] = input.level},
    badgeAttributes = {"40000102:334:0", "40000103:" .. (43 + 14 * input.level) .. ":550", "40000104:18:0"},
    power = 1337}
  local otherCard = {uin = uin, cardUid = 72, cardId = 10000118, power = 777}
  local otherBadge = {uin = uin, badgeUid = 62, badgeId = 21080232, level = 5, locked = true}
  local profile = store.load()
  profile.items = {item(10, 21000003, 5000), item(11, 21010101, 3), item(12, 21010102, 3),
    item(13, 21010103, 3), item(14, 21010104, 3), item(15, 21000004, 1)}
  profile.badges = {badge, otherBadge}
  profile.badgeSyncKey = 20
  profile.cardList = {card, otherCard}
  profile.cardSyncKey = 30
  profile.itemsDirty = true
  profile.energyState = {lastSettleStamp = os.time() - 1000, nextRecoverStamp = os.time() - 500}
  store.save(profile)
  local Profile = require("OfflineProfile")
  local alternate = Profile.new_store("other-badge-slot")
  alternate.save({actor = {uin = uin}, badges = {otherBadge}})
  local alternatePath = "/mem/StarfallOffline/other-badge-slot/profile.json"
  local alternateBytes = disk.ReadAllText(alternatePath)
  ActorData.SaveBadgeData({badges = profile.badges, syncKey = 20})
  ActorData.SaveCardData({cardList = profile.cardList, syncKey = 30})
  ActorData.SaveItemData({items = profile.items, syncKey = 40})

  local badgeMessages, badgeRedDots, itemMessages = 0, 0, 0
  WinResConfig.BadgeWindow = {name = "badge"}
  WindowMsgEnum.BadgeWindow = {LV_UP = "level-up"}
  RED_DOT_DATA_TYPE.BADGE = "badge"
  UIMgr.SendWindowMessage = function(_, window, message)
    eq(window, "badge", "response goes to original badge window")
    eq(message, "level-up", "original badge level-up message")
    badgeMessages = badgeMessages + 1
  end
  UIMgr.SendBroadcastMessage = function() itemMessages = itemMessages + 1 end
  RedDotMgr.UpdateNode = function(node)
    if node == RED_DOT_DATA_TYPE.BADGE then badgeRedDots = badgeRedDots + 1 end
  end
  for _, name in ipairs({"DecomposeBadgeRsp", "ClearBadgeNewTagRsp", "SwitchBadgeRsp", "ResetBadgeRsp", "ConfirmResetBadgeRsp"}) do
    Proto.MsgName[name] = name
  end
  require("BadgeService")

  if case == "legacy-replay" then
    local sequence = Net.msgSequence
    local key = "badge:LevelupBadgeReq:" .. offline.transactionSession .. ":" .. sequence
    store.settle_once(key, function(_)
      return {badgeInfo = badge, cardInfo = card}
    end)
    local before, revision = readPrimary(), store.revision()
    local reopened = Profile.new_store("archive")
    local levelUp = require("OfflineBadges").new(reopened, offline.transactionSession).handlers.LevelupBadgeReq
    local old = levelUp(nil, {sequence = sequence})
    assertSame(old, reopened.load().processed_transactions[key].result, "historical successful receipt")
    eq(old.badgeInfo.viceAttributes[4], 40005508, "historical random result survives fresh store")
    eq(old.badgeInfo.attributeLevels["40005508"], 3, "historical attribute level survives")
    BadgeService.LevelupBadgeReq(61, input.materials)
    flush()
    eq(responses[#responses].envelope.head.retCode, 0, "routed replay is successful")
    eq(badgeMessages, 1, "original listener consumes saved response")
    eq(readPrimary(), before, "replay did not spend or advance recovery")
    eq(store.revision(), revision, "replay does not advance revision")
    input.warning = "随机强化"
  end

  local before, backup, revision = readPrimary(), disk.ReadAllText(primaryPath .. ".bak"), store.revision()
  local loaded = store.load()
  local priorMessages, priorRedDots, priorItemMessages, priorResponses = badgeMessages, badgeRedDots, itemMessages, #responses
  local sequence = Net.msgSequence
  local key = "badge:LevelupBadgeReq:" .. offline.transactionSession .. ":" .. sequence
  BadgeService.LevelupBadgeReq(61, input.materials)
  flush()
  local reply = responses[#responses].envelope
  local saved = Profile.new_store("archive").load()

  if input.warning or case == "materials" then
    if reply.head.retCode == 0 then
      local nextBadge = reply.body.badgeInfo
      print(string.format("legacy committed level=%d vice4=%s firstViceLevel=%s gold=%d item13=%d item14=%d revision=%d",
        nextBadge.level, tostring(nextBadge.viceAttributes[4]),
        tostring(nextBadge.attributeLevels[tostring(badge.viceAttributes[1])]),
        saved.items[1].count, saved.items[4].count, saved.items[5].count, store.revision()))
    end
    eq(reply.head.retCode, input.warning and -1000 or -1, "upgrade boundary response")
    if input.warning then
      assert(FloatTipsUtil.lastText:find(input.warning, 1, true), "specific original UI warning")
      eq(next(reply.body), nil, "unavailable reason stays outside of the response payload")
    end
    eq(#responses, priorResponses + 1, "only the failed response is dispatched")
    eq(badgeMessages, priorMessages, "no badge success notification")
    eq(badgeRedDots, priorRedDots, "no badge red-dot update")
    eq(itemMessages, priorItemMessages, "no inventory notification")
    eq(store.revision(), revision, "no upgrade or energy save")
    eq(readPrimary(), before, "primary file bytes unchanged")
    eq(disk.ReadAllText(primaryPath .. ".bak"), backup, "backup file bytes unchanged")
    assertSame(saved, loaded, "reopened profile including items, cards, badges, keys and receipts")
    eq((saved.processed_transactions or {})[key], nil, "no receipt for failed request")
    eq(ActorData.GetItemCount(21000003), 5000, "client coin cache unchanged")
  else
    eq(reply.head.retCode, 0, "supported upgrade response")
    eq(store.revision(), revision + 1, "only one transaction write")
    eq(badgeMessages, 1, "original BadgeService delivers the growth")
    eq(badgeRedDots, 1, "original BadgeService refreshes badge indicator")
    local current = ActorData.GetBadgeInfoByUid(61)
    eq(current.level, input.newLevel, "level from original table")
    eq(current.exp, input.newExp, "experience left at current level")
    eq(current.costGold, 75 + input.gained, "original model's gold cost")
    eq(current.attributeLevels["40005401"], input.newLevel, "main attribute map retains JSON keys")
    assertSame(current.viceAttributes, badge.viceAttributes, "original secondary attributes")
    assertSame(current.resetViceAttributeLevels, badge.resetViceAttributeLevels, "unconfirmed old reset fields")
    eq(current.locked, true, "badge lock survives growth")
    eq(current.isNew, true, "existing new tag survives growth")
    assertSame(saved.badges[1], current, "original consumer uses persisted badge")
    assertSame(saved.badges[2], loaded.badges[2], "other badge")
    assertSame(saved.cardList[2], loaded.cardList[2], "other card")
    assertSame(saved.energyState, loaded.energyState, "upgrade does not save independent energy")
    eq(saved.badgeSyncKey, 21, "badge sync key advances once")
    eq(ActorData.GetItemCount(21000003), 5000 - input.gained, "consumer sees the charged gold")
    eq(saved.items[3].count, 2, "one item with 300 experience spent")
    assert(saved.processed_transactions[key], "successful transaction was persisted")
    local worn = ActorData.GetCardList()[1]
    if input.newLevel == input.level then
      eq(saved.cardSyncKey, 30, "experience alone does not advance the card key")
      assertSame(worn, loaded.cardList[1], "existing worn card at unchanged level")
    else
      eq(saved.cardSyncKey, 31, "new main attribute advances card key once")
      require("BadgeData")
      eq(BadgeData.GetAttribute(current.level, current.mainAttribute), 57, "original badge consumer main attribute")
      eq(worn.badgeAttributes[2], "40000103:57:550", "card consumer sees the exact attack bonus")
      eq(worn.badgeId2Levels[21080231], 1, "card consumer sees the badge level")
      assertSame(saved.cardList[1], worn, "original consumer uses persisted card")
    end
  end
  eq(disk.ReadAllText(alternatePath), alternateBytes, "other slot file bytes unchanged")
end

return M
