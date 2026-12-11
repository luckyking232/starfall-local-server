local originalRequire = require
local path = CS.UnityEngine.Application.persistentDataPath
require = function(name)
  if name == "OfflineProfile" or name == "OfflineJson" then
    return assert(loadfile(path .. "/StarfallOffline/lua/" .. name .. ".lua"))()
  end
  return originalRequire(name)
end
CS.xasset.Assets.Updatable = false
CS.SDKManager.Instance.UseSDK = false
originalRequire("LoginMgr")
originalRequire("LoginData")
originalRequire("LoginService")
Json = originalRequire("Json")
local store = require("OfflineProfile").new_store("dispatch-research")
local existing = store.load()
if existing then
  existing.actor.level = 21
  existing.actor.faceId = existing.cardList[1].fashionId
  existing.actor.actorHead = existing.actor.actorHead or {}
  existing.actor.actorHead.fashionId = existing.cardList[1].fashionId
  existing.manorExploration = existing.manorExploration or {}
  existing.manorExploration.localSimulation = true
  existing.manorExploration.reconstructed = true
  existing.manorExploration.entryMode = "local_reconstructed"
  existing.manorExploration.rookieFinished = true
  existing.manorExploration.rookieReward = false
  store.save(existing)
end
if not existing then
  local cards = {}
  for index, job in ipairs({5, 4, 2, 1}) do
    local cardId
    for _, config in pairs(TableData.GetTable("BaseCard")) do
      if config.type == job then
        cardId = config.id
        break
      end
    end
    assert(cardId, "missing real card for dispatch fixture")
    local config = TableData.GetConfig(cardId, "BaseCard")
    cards[index] = {
      cardUid = 800000000000000600 + index,
      uin = 10001,
      cardId = cardId,
      level = 71,
      quality = 2,
      grade = 0,
      star = config.star,
      exp = 0,
      power = 0,
      skill2Level = {},
      gradeUpSkills = {},
      attributes = {},
      fashionId = config.fashion_id,
      ownFashionIds = {[config.fashion_id] = os.time()},
      wearBadgeUids = {},
      badgeSuitIds = {},
      badgeAttributes = {},
      badgeId2Levels = {},
      focus = false,
    }
  end
  store.save({
    actor = {
      uin = 10001,
      openId = "dispatch-research",
      name = "派遣测试档（本地）",
      level = 21,
      exp = 0,
      power = 0,
      faceId = cards[1].fashionId,
      createStamp = os.time(),
      loginDays = 1,
      platform = 1,
      channel = "offline",
      deviceId = "dispatch-research-device",
      curPlatform = 1,
      changeNameCount = 0,
      actorHead = {fashionId = cards[1].fashionId, headId = 0, headRectId = 0, headRectItemUid = 0, headRectStamp = 0, headRectExtra = 0},
      showFashionIds = {},
      showFashionIndex = 0,
      birthday = 0,
      activeHandBookGrowId = 0,
      attrItemIds = {},
    },
    items = {
      {itemUid = 1, uin = 10001, itemId = 21000001, count = 100, expireStamp = 0},
      {itemUid = 2, uin = 10001, itemId = 21000024, count = 100, expireStamp = 0},
      {itemUid = 3, uin = 10001, itemId = 21000003, count = 100000, expireStamp = 0},
      {itemUid = 4, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0},
    },
    nextItemUid = 100000,
    cardList = cards,
    badges = {},
    teams = {},
    sceneInfos = {{
      sceneType = 1,
      currentChapter = 50000101,
      unlocked = true,
      inOpenTime = true,
      totalPassed = 1,
      currentStage = 50110102,
      currentStageOpen = true,
      rewardedChapter = 0,
    }},
    nextBattleSeqId = 1,
    processed_battles = {},
    battleResults = {},
    manorExploration = {
      localSimulation = true,
      reconstructed = true,
      entryMode = "local_reconstructed",
      rookieFinished = true,
      rookieReward = false,
    },
    testFixture = {localSimulation = true, note = "派遣测试档，非真实账号"},
  })
end
local slot = assert(io.open(path .. "/StarfallOffline/profile-slot.txt", "w"))
slot:write("dispatch-research")
slot:close()
local result = assert(loadfile(path .. "/o.dispatch-production.lua"))()
local function log(text)
  local file = assert(io.open(path .. "/offline_dispatch_open.txt", "a"))
  file:write(tostring(os.time()) .. " " .. tostring(text) .. "\n")
  file:close()
end
log("probe-scheduled")
LeanTween.delayedCall(45, function()
  log("map-enter-begin")
  AbyssExploreMgr.Enter(EXPLORE_MAP_ID.ABYSS)
  log("map-enter-returned")
end)
LeanTween.delayedCall(65, function()
  local ok, err = xpcall(function()
    local events = AbyssExploreData.GetEventsByType(AbyssExploreEventID.EXPLORE_AFK)
    log("goto-begin count=" .. tostring(#events) .. " exists=" .. tostring(AbyssExploreMgr.Exists(EXPLORE_MAP_ID.ABYSS)))
    local event = events[1]
    assert(event and event.eventId == 76201103, "original dispatch event is missing")
    AbyssExploreService.TriggerEventReq(event.gridId, "-16:20", event.eventId, 7, "")
    log("TRIGGER_EVENT=" .. tostring(event.eventId))
    require("AbyssExploreEventHandler").OnHandleEvent(event)
    log("ON_HANDLE_EVENT=" .. tostring(event.eventId))
  end, debug.traceback)
  if not ok then log(err) end
end)
return result
