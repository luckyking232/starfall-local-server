local root, case = arg[1], arg[2]
package.path = root .. "/patches/lua/?.lua;" .. package.path
local source = root .. "/outputs/game-source-134405/"
Json = dofile(source .. "Json.lua")

local files = {}
CS = {
  System = {IO = {
    Directory = {CreateDirectory = function() end},
    File = {
      Exists = function(path) return files[path] ~= nil end,
      ReadAllText = function(path) return assert(files[path]) end,
      WriteAllText = function(path, text) files[path] = text end,
      Copy = function(from, to) files[to] = assert(files[from]) end,
      Delete = function(path) files[path] = nil end,
    },
  }},
  UnityEngine = {PlayerPrefs = {SetInt = function() end}},
}
Application = {persistentDataPath = "/mem"}

local storeModule = require("OfflineProfile")
local store = storeModule.new_store("old-slot")
local uid = 418719183602224999
local frameUid = 418719183602225001
local expiredFrameUid = 418719183602225002
local future = os.time() + 86400
local initial = {
  actor = {uin = 123456, level = 18, name = "Local", birthday = 0, faceId = 301,
    archiveExtra = "keep", actorHead = {fashionId = 301, headId = 0}, showFashionIndex = 0},
  cardList = {{cardId = 101, cardUid = uid, quality = 1, fashionId = 306, ownFashionIds = {[304] = 1}}},
  ownFashions = {[304] = 1, [305] = 1},
  selfDetail = {hideResource = true, displayCards = {}, winCount = 11, city = "archive"},
  finishedGuides = {{uin = 123456, guideId = 501, steps = {601}, stamp = 100}},
  items = {
    {uin = 123456, itemUid = 1, itemId = 1001, count = 100, expireStamp = 0},
    {uin = 123456, itemUid = 2, itemId = 401, count = 1, expireStamp = 0},
    {uin = 123456, itemUid = frameUid, itemId = 402, count = 6, expireStamp = future},
    {uin = 123456, itemUid = expiredFrameUid, itemId = 402, count = 6, expireStamp = 1},
  },
}
store.save(initial)

local configs = {
  BaseCard = {[101] = {fashion_id = 301, fashion_ids = {301, 302, 303}}},
  BaseCardQualityUp = {[101001] = {unlock_fashion_id = 302}, [101002] = {unlock_fashion_id = 303}},
  BaseFashion = {[301] = {}, [302] = {}, [303] = {}, [304] = {}, [305] = {}, [306] = {}},
  BaseItem = {[401] = {type = 108}, [402] = {type = 109, effect_value = "1"}, [1001] = {type = 1}},
  BaseFixed = {[70010010] = {array_value = "1:1001:300"}},
  BaseGuideProcess = {[501] = {step1 = {601, 602}, step1_ = {604}, key1 = 602}, [502] = {step1 = {603}, key1 = 603}},
  BaseGuideStep = {[601] = {}, [602] = {}, [603] = {}, [604] = {}},
}
TableData = {GetConfig = function(id, name) return configs[name][id] end}
ProtoEnum = {ITEM_TYPE = {HEAD_ITEM = 108, HEAD_RECT_ITEM = 109}}

local lastRequest
Proto = {MsgName = setmetatable({}, {__index = function(_, name) return name end})}
Net = {
  AddListener = function() end,
  Send = function(name, msg) lastRequest = {name = name, msg = msg} end,
}
ActorMgr = {ShowUin = function() end}
LoginData = {GetCurServerTime = os.time}
WindowMsgEnum = {
  Common = {E_MSG_ITEM_CHANGE = "items", E_MSG_ACTOR_INFO_CHANGE = "actor"},
  PlayerWindow = {BAG_ITEM_SHOW = "hide"},
}
WinResConfig = {PlayerWindow = {name = "PlayerWindow"}}
local lastWindowMessage, lastBroadcast
UIMgr = {
  SendBroadcastMessage = function(_, name) lastBroadcast = name end,
  SendWindowMessage = function(_, _, name) lastWindowMessage = name end,
}
function table.contain(list, value)
  for _, item in ipairs(list) do
    if item == value then return true end
  end
  return false
end
dofile(source .. "ActorData.lua")
dofile(source .. "ActorService.lua")
ActorData.SaveActorData(initial.actor)
ActorData.SaveItemData({items = initial.items, syncKey = 0})
ActorData.SaveGuideProgress({finishedGuides = initial.finishedGuides})

local moduleAvailable, actorModule = pcall(require, "OfflineActor")
assert(moduleAvailable, "missing local implementation for " .. case .. ": " .. tostring(actorModule))
local handlers = actorModule.new(store, 7).handlers
local function call(name, body, sequence)
  local handler = handlers[name]
  assert(type(handler) == "function", "missing local handler " .. name)
  return handler(body, {sequence = sequence or 1})
end

local function rejected(name, body, sequence, message)
  local prior, revision = store.export_text(), store.revision()
  local ok = pcall(call, name, body, sequence)
  assert(not ok, message)
  assert(store.revision() == revision and store.export_text() == prior, "rejected request must preserve the slot")
end

local cases = {}

function cases.settings()
  local serialized = '{"ui_fps":1,"enabled":"1","other":25}'
  ActorService.SaveSettingsReq(serialized, 4, 1)
  assert(lastRequest.msg.value == "1", "original settings request serializes op value as a string")
  ActorService.DealSaveSettingsRsp(call(lastRequest.name, lastRequest.msg))
  local revision = store.revision()
  call("SaveSettingsReq", {settings = "bad replay"})
  assert(store.revision() == revision, "replay checks the first receipt before validating a changed body")
  rejected("SaveSettingsReq", {settings = '{"broken":'}, 2, "reject invalid JSON settings")
  rejected("SaveSettingsReq", {settings = serialized, opType = 5, value = "2"}, 3, "reject invalid tagged settings")
  rejected("SaveSettingsReq", {settings = serialized, opType = 99, value = "1"}, 3, "reject unknown opType")
  rejected("SaveSettingsReq", {settings = serialized, value = "1"}, 3, "reject value without opType")
  local restarted = storeModule.new_store("old-slot")
  assert(restarted.load().settings == serialized, "serialized settings must survive restart, byte for byte")
  assert(restarted.load().processed_transactions["actor:SaveSettingsReq:7:1"], "use the actor transaction key")

  local preferences = {}
  PlayerPrefsUtil = {
    SetString = function(key, value) preferences[key] = value end,
    GetInt = function() return 1 end,
  }
  PLAYER_PREF_ENUM = setmetatable({}, {__index = function(_, key) return key end})
  PLAYER_PREF_DEFAULT_VALUE = {}
  SoundManager = setmetatable({}, {__index = function() return function() end end})
  local settingUtil = dofile(source .. "SettingUtil.lua")
  settingUtil.ParseSetting(restarted.load().settings)
  assert(preferences.ui_fps == 1 and preferences.enabled == "1" and preferences.other == 25,
    "the original settings parser restores all persisted preferences with their types")

  local other = storeModule.new_store("other-slot")
  other.save({actor = {uin = 123457, name = "Other"}})
  actorModule.new(other, 7).handlers.SaveSettingsReq({settings = '{"other":3}'}, {sequence = 1})
  assert(other.load().settings == '{"other":3}' and restarted.load().settings == serialized, "slot isolation")
  actorModule.new(restarted, 8).handlers.SaveSettingsReq({settings = '{"newSession":1}'}, {sequence = 1.0})
  local receipt = restarted.load().processed_transactions["actor:SaveSettingsReq:8:1"]
  assert(receipt and restarted.load().settings == '{"newSession":1}', "a new session may reuse the sequence")
end

function cases.detail()
  call("SetProfileDisplayCardsReq", {cardIds = {101}})
  local persisted = storeModule.new_store("old-slot").load()
  assert(persisted.selfDetailDirty and persisted.selfDetail.displayCards[1] == 101, "store display card config ID")
  assert(persisted.cardList[1].cardUid == uid, "64-bit UID is neither a display ID nor changed by storage")
  rejected("SetProfileDisplayCardsReq", {cardIds = {101, 101}}, 2, "reject duplicate cards")
  rejected("SetProfileDisplayCardsReq", {cardIds = {uid}}, 2, "reject int64 card UID as int32 card ID")
  rejected("SetProfileDisplayCardsReq", {cardIds = {102}}, 2, "reject unowned cards")
  rejected("SetProfileDisplayCardsReq", {cardIds = {[2] = 101}}, 2, "reject sparse lists")
  local expanded = store.load()
  table.insert(expanded.cardList, {cardId = 102, cardUid = uid + 1})
  table.insert(expanded.cardList, {cardId = 103, cardUid = uid + 2})
  store.save(expanded)
  local hole = {101, 102, 103}
  hole[2] = nil
  rejected("SetProfileDisplayCardsReq", {cardIds = hole}, 2, "reject holes even when Lua reports the final index as the length")
  ActorService.SetProfileShowResourceReq(false)
  ActorService.DealSetProfileShowResourceRsp(call(lastRequest.name, lastRequest.msg))
  assert(lastWindowMessage == "hide", "original resource consumer refreshes its window")
  persisted = store.load()
  assert(persisted.selfDetail.hideResource == false and persisted.selfDetail.winCount == 11 and persisted.selfDetail.city == "archive")
  assert(persisted.actor.archiveExtra == "keep" and not persisted.sceneDirty and not persisted.itemsDirty)
  call("SetProfileDisplayCardsReq", {cardIds = {}}, 2)
  assert(#store.load().selfDetail.displayCards == 0, "clearing the last display card is valid")
end

function cases.birthday()
  rejected("SetBirthdayReq", {birthday = 230}, 1, "reject impossible February date")
  rejected("SetBirthdayReq", {birthday = 0}, 1, "reject clearing birthday through the setter")
  local response = call("SetBirthdayReq", {birthday = 229})
  ActorService.SetBirthdayRsp(response)
  assert(ActorData.GetBirthday() == 229 and response.actor.archiveExtra == "keep", "the client saves full actor data")
  local revision = store.revision()
  assert(call("SetBirthdayReq", {birthday = 1231}).actor.birthday == 229 and store.revision() == revision, "replay returns first birthday")
  rejected("SetBirthdayReq", {birthday = 1231}, 2, "a previously set birthday cannot be changed")
  assert(storeModule.new_store("old-slot").load().actor.birthday == 229, "birthday survives restart")
end

function cases.fashion()
  rejected("SetCardFashionShowReq", {showFashionIds = {303}}, 2, "reject fashion from a locked quality")
  rejected("SetCardFashionShowReq", {showFashionIds = {301, 301}}, 2, "reject duplicate fashion")
  rejected("SetCardFashionShowReq", {showFashionIds = {301, 302, 303, 304, 305, 306}}, 2, "reject more than five fashions")
  local response = call("SetCardFashionShowReq", {showFashionIds = {305, 302, 304, 301, 306}})
  ActorService.SetCardFashionShowRsp(response)
  assert(ActorData.GetActorInfo().showFashionIds[1] == 305 and ActorData.GetActorInfo().showFashionIds[3] == 304,
    "original fashion consumer keeps selected order")
  assert(response.actor.archiveExtra == "keep" and store.load().actor.showFashionIds[2] == 302)
  assert(response.actor.showFashionIds[5] == 306, "an equipped archived fashion is displayable without its ownership map")
  assert(not store.load().fashionDirty and not store.load().selfDetailDirty, "does not overwrite ownership or self detail")
end

function cases.head()
  rejected("ChangeFaceReq", {faceId = 303}, 2, "reject legacy face without the fashion unlocked")
  ActorService.DealChangeFaceRsp(call("ChangeFaceReq", {faceId = 302}))
  assert(ActorData.GetFaceId() == 302 and store.load().actor.actorHead.fashionId == 301, "legacy setter only changes faceId")
  rejected("ChangeHeadReq", {head = {fashionId = 303}}, 2, "reject locked member portrait")
  rejected("ChangeHeadReq", {head = {fashionId = 305}}, 2, "account-only special fashion is not a member portrait")
  rejected("ChangeHeadReq", {head = {headId = false}}, 2, "false is not an omitted int32 field")
  rejected("ChangeHeadReq", {head = {headId = 401, fashionId = 301}}, 2, "reject mixing portrait types")
  rejected("ChangeHeadReq", {head = {headId = 1001}}, 2, "ordinary item cannot be a portrait")
  rejected("ChangeHeadReq", {head = {headId = 401, headRectId = 402, headRectItemUid = 2}}, 2, "reject UID for a different item")
  rejected("ChangeHeadReq", {head = {headId = 401, headRectId = 402, headRectItemUid = expiredFrameUid}}, 2,
    "reject an expired frame")
  local result = call("ChangeHeadReq", {head = {headId = 401, headRectId = 402, headRectItemUid = tostring(frameUid),
    headRectStamp = future + 1, headRectExtra = 99}})
  ActorService.DealChangeHeadRsp(result)
  local head = ActorData.GetHeadInfo()
  assert(head.headId == 401 and head.headRectItemUid == frameUid, "owned portrait and exact 64-bit frame UID")
  assert(head.headRectStamp == future and head.headRectExtra == 6, "rank and expiry come from the owned frame")
  local replay = call("ChangeHeadReq", {head = {}}, 1)
  assert(replay.head.headRectItemUid == frameUid, "replay preserves the first selected frame")
  local cleared = call("ChangeHeadReq", {head = {headId = 401}}, 2)
  assert(cleared.head.headRectId == 0 and cleared.head.headRectExtra == 0, "the default frame clears stale frame data")
end

cases["retained-portrait"] = function()
  local profile = store.load()
  profile.actor.actorHead = {fashionId = 303, headId = 0}
  store.save(profile)
  rejected("ChangeHeadReq", {head = {fashionId = 303, headRectId = 402, headRectItemUid = frameUid}}, 1,
    "changing the frame must revalidate the currently selected fashion portrait")

  profile.actor.actorHead = {fashionId = 0, headId = 401}
  table.remove(profile.items, 2)
  store.save(profile)
  rejected("ChangeHeadReq", {head = {headId = 401, headRectId = 402, headRectItemUid = frameUid}}, 2,
    "changing the frame must revalidate the currently selected item portrait")
end

cases["retained-frame"] = function()
  local profile = store.load()
  profile.actor.actorHead = {fashionId = 301, headId = 0, headRectId = 402,
    headRectItemUid = expiredFrameUid, headRectStamp = 1, headRectExtra = 6}
  store.save(profile)
  -- Selecting another portrait carries the current frame ID and UID in the original request.
  local response = call("ChangeHeadReq", {head = {headId = 401, headRectId = 402,
    headRectItemUid = expiredFrameUid, headRectStamp = 1, headRectExtra = 6}})
  assert(response.head.headId == 401 and response.head.headRectId == 0 and response.head.headRectItemUid == 0,
    "a portrait change clears an expired carried frame")
  assert(store.load().actor.actorHead.headRectExtra == 0, "the expired frame's metadata is not stored again")

  profile = store.load()
  profile.actor.actorHead = {headId = 401, headRectId = 402, headRectItemUid = frameUid,
    headRectStamp = future, headRectExtra = 7}
  store.save(profile)
  response = call("ChangeHeadReq", {head = {fashionId = 302, headRectId = 402, headRectItemUid = frameUid}}, 2)
  assert(response.head.headRectItemUid == frameUid and response.head.headRectExtra == 7,
    "an owned, in-date carried frame retains its archive metadata")

  profile = store.load()
  profile.actor.actorHead.headRectItemUid = 90
  store.save(profile)
  response = call("ChangeHeadReq", {head = {headId = 401, headRectId = 402, headRectItemUid = 90}}, 3)
  assert(response.head.headRectId == 0, "a carried frame that is no longer owned is cleared")
end

function cases.guide()
  rejected("FinishGuideReq", {guideId = 501, step = 603}, 3, "existing step from a different guide is invalid")
  rejected("FinishGuideReq", {guideId = 777, step = 602}, 3, "unknown guide is invalid")
  ActorService.DealFinishGuideRsp(call("FinishGuideReq", {guideId = 501, step = 602}))
  assert(ActorData.GetGuideInfo()[1].steps[2] == 602, "original client consumes guide response")
  call("FinishGuideReq", {guideId = 501, step = 602}, 2)
  call("FinishGuideReq", {guideId = 501, step = 604}, 3)
  call("FinishGuideReq", {guideId = 502, step = 603}, 4)
  local restarted = storeModule.new_store("old-slot").load()
  assert(restarted.guideDirty and restarted.finishedGuides[1].stamp == 100 and #restarted.finishedGuides[1].steps == 3)
  assert(restarted.finishedGuides[2].guideId == 502 and #restarted.finishedGuides[2].steps == 1)
  assert(#restarted.finishedGuides == 2 and restarted.openFeatures == nil, "only reported steps are persisted")
end

function cases.items()
  local current = store.load()
  current.items[1].count = 10
  table.remove(current.items, 2)
  store.save(current)
  local oldKey = 418719183602225005
  ActorData.SaveItemData({items = initial.items, syncKey = oldKey})
  ActorService.SyncItemsReq()
  local response = call(lastRequest.name, lastRequest.msg)
  assert(response.cliReq and response.lastSyncKey == oldKey and response.syncKey ~= oldKey, "emit current sync key")
  assert(response.delItemUidLst[1] == 2 and #response.items == 3, "remove stale local items and return current data")
  ActorService.DealSyncItemsRsp(response)
  assert(ActorData.GetItemCount(1001) == 10 and ActorData.GetItemCount(401) == 0 and lastBroadcast == "items")
  assert(ActorData.GetItemSyncKey() == response.syncKey and ActorData.GetItemInfoByUid(frameUid) ~= nil,
    "real consumer saves the returned key and 64-bit UIDs")
  local restart = storeModule.new_store("old-slot")
  local replay = actorModule.new(restart, 7).handlers.SyncItemsReq({syncKey = 0}, {sequence = 1})
  assert(replay.lastSyncKey == oldKey and replay.syncKey == response.syncKey and #replay.delItemUidLst == 0)
  rejected("SyncItemsReq", {syncKey = false}, 2, "false is not an omitted int64 field")
  rejected("SyncItemsReq", {syncKey = -1}, 2, "invalid sync key fails without a receipt")
  assert(not restart.load().itemsDirty, "reserving a sync key does not change item ownership")
end

cases["sync-receipt"] = function()
  local earlier = call("SyncItemsReq", {syncKey = 0}, 1)
  local profile = store.load()
  profile.items[1].count = 20
  local newUid = frameUid + 8
  table.insert(profile.items, {uin = 123456, itemUid = newUid, itemId = 401, count = 3})
  store.save(profile)
  local newest = call("SyncItemsReq", {syncKey = earlier.syncKey}, 2)
  local revision = store.revision()
  local replay = call("SyncItemsReq", {syncKey = 99}, 1)
  assert(replay.lastSyncKey == 0 and replay.syncKey == newest.syncKey, "replayed sync keeps the original request key and the newest authoritative key")
  assert(replay.items[1].count == 20 and replay.items[5].itemUid == newUid, "sync replies never reuse an older inventory")
  local receipt = store.load().processed_transactions["actor:SyncItemsReq:7:1"].result
  assert(receipt.items == nil and receipt.delItemUidLst == nil and store.revision() == revision,
    "sync receipts only reserve key metadata and a replay does not write")
end

function cases.rename()
  SensitiveWordsUtil = {IsContainBlockedWord = function(name) return name == "blocked" end}
  rejected("ChangeNameReq", {name = " x　"}, 1, "strip UI spaces before requiring two UTF-8 characters")
  rejected("ChangeNameReq", {name = "x\255"}, 1, "reject invalid UTF-8")
  rejected("ChangeNameReq", {name = "blocked"}, 1, "respect a loaded local name filter")
  ActorService.DealChangeNameRsp(call("ChangeNameReq", {name = "新 名"}))
  assert(ActorData.GetName() == "新名" and ActorData.GetChangNameCount() == 1, "first change is free")
  assert(store.load().items[1].count == 100 and not store.load().itemsDirty)
  rejected("ChangeNameReq", {name = "Another"}, 2, "insufficient paid balance rolls back")
  local funded = store.load()
  table.insert(funded.items, {uin = 123456, itemUid = 5, itemId = 1001, count = 225, expireStamp = 0})
  store.save(funded)
  local paid = call("ChangeNameReq", {name = "Another"}, 2)
  assert(paid.actor.changeNameCount == 2 and paid.actor.archiveExtra == "keep")
  local restarted = storeModule.new_store("old-slot")
  local replay = actorModule.new(restarted, 7).handlers.ChangeNameReq({name = "Ignored"}, {sequence = 2})
  assert(replay.actor.name == "Another" and replay.actor.changeNameCount == 2)
  assert(restarted.load().items[1].count == 0 and restarted.load().items[5].count == 25 and restarted.load().itemsDirty,
    "paid transaction consumes only configured item stacks once")
end

local function checkRenameLimit(tooLong, valid, expected)
  local profile = store.load()
  profile.actor.changeNameCount = 2
  profile.items[1].count = 340
  store.save(profile)
  rejected("ChangeNameReq", {name = tooLong}, 1, "a nine-character name must not settle the paid rename")
  local unchanged = store.load()
  assert(unchanged.items[1].count == 340 and unchanged.actor.changeNameCount == 2, "long name does not charge or increment the count")
  assert(not (unchanged.processed_transactions or {})["actor:ChangeNameReq:7:1"], "long name has no receipt")

  local response = call("ChangeNameReq", {name = valid}, 1)
  assert(response.actor.name == expected and response.actor.changeNameCount == 3, "eight characters after dropping spaces are valid")
  assert(store.load().items[1].count == 40, "the valid paid rename charges once")
end

cases["rename-ascii-limit"] = function()
  checkRenameLimit("123456789", "1234 56　78", "12345678")
end

cases["rename-cjk-limit"] = function()
  checkRenameLimit("甲乙丙丁戊己庚辛壬", "甲乙 丙丁　戊己庚辛", "甲乙丙丁戊己庚辛")
end

assert(cases[case], "unknown case")()
print("OFFLINE_ACTOR_LUA_OK " .. case)
