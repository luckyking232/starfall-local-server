local net = require("Net")
local loginWindow = require("LoginWindow")
local pb = require("pb")
local Proto = require("Proto")
local offlineTime = require("OfflineTime")

local function bootTrace(stage)
  local file = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_boot_trace.txt", "a")
  if file then
    file:write(stage .. "\n")
    file:close()
  end
end

bootTrace("bootstrap")

local offline = {
  installed = false,
  unimplemented = {},
  profile = {
    actor = {
      openId = "offline-local",
      uin = 10001,
      exp = 0,
      level = 1,
      power = 0,
      name = "单机玩家",
      faceId = 0,
      createStamp = os.time(),
      loginDays = 1,
      platform = 1,
      channel = "offline",
      deviceId = "offline-device",
      curPlatform = 1,
      changeNameCount = 0,
      actorHead = {},
      showFashionIds = {},
      showFashionIndex = 0,
      birthday = 0,
      activeHandBookGrowId = 0,
      attrItemIds = {}
    },
    items = {
      {itemUid = 1, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0}
    },
    nextItemUid = 100000,
    cardList = {},
    badges = {},
    teams = {},
    sceneInfos = {
      {
        sceneType = 1,
        currentChapter = 50000101,
        unlocked = true,
        inOpenTime = true,
        totalPassed = 1,
        currentStage = 50110102,
        currentStageOpen = true,
        rewardedChapter = 0
      }
    },
    nextBattleSeqId = 1,
    processed_battles = {},
    battleResults = {}
  }
}

local function now()
  return os.time()
end

local handlers = {}
bootTrace("archive:begin")
local archive = require("OfflineArchive").new(CS.UnityEngine.Application.persistentDataPath .. "/StarfallOffline/archive")
bootTrace("archive:" .. tostring(archive.available))
offline.archive = archive
local selectedSlot = archive.available and "archive" or "default"
local slotFile = io.open(CS.UnityEngine.Application.persistentDataPath .. "/StarfallOffline/profile-slot.txt", "rb")
if slotFile then
  local slot = slotFile:read("a"):match("^([%w_%-]+)%s*$")
  slotFile:close()
  if not slot then
    error("存档槽位名称无效")
  end
  selectedSlot = slot
end
archive.active = archive.available and selectedSlot == "archive"
bootTrace("slot:" .. selectedSlot)
local profileStore = require("OfflineProfile").new_store(selectedSlot)
offline.store = profileStore
local existingProfile = profileStore.load()
bootTrace("profile:" .. tostring(existingProfile ~= nil))
local profile = existingProfile or offline.profile
local changed = false
if archive.available then
  if selectedSlot == "archive" then
    _, changed = archive:seed_profile(profile)
  else
    changed = archive:seed_research_profile(profile)
  end
end
if not existingProfile or changed then
  bootTrace("save:begin")
  profileStore.save(profile)
  bootTrace("save:end")
end
bootTrace("battle:begin")
local offlineBattle = require("OfflineBattle")
local battle = offlineBattle.new(profileStore)
offline.battle = battle
offline.profile = battle.initialize_profile()
bootTrace("battle:end")
local expedition = require("OfflineExpedition")
local transactionProfile = profileStore.load()
if type(transactionProfile.transactionSession) ~= "number"
    or transactionProfile.transactionSession < 0
    or transactionProfile.transactionSession % 1 ~= 0 then
  transactionProfile.transactionSession = 0
end
transactionProfile.transactionSession = transactionProfile.transactionSession + 1
profileStore.save(transactionProfile)
local transactionSession = transactionProfile.transactionSession
offline.transactionSession = transactionSession
local actor = require("OfflineActor").new(profileStore, transactionSession)
local seals = require("OfflineSeals").new(profileStore, transactionSession)
seals.initialize_profile()
local team = require("OfflineTeam").new(profileStore, transactionSession)
offline.team = team
local growth = require("OfflineGrowth").new(profileStore, transactionSession)
offline.growth = growth
local badges = require("OfflineBadges").new(profileStore, transactionSession)
offline.badges = badges
local gacha = require("OfflineGacha").new(profileStore, transactionSession)
offline.gacha = gacha
local energy = require("OfflineEnergy").new(profileStore, transactionSession)
offline.energy = energy
local bag = require("OfflineBag").new(profileStore, transactionSession, energy)
local chapterRewards = require("OfflineChapterRewards").new(profileStore, transactionSession)
local collection = require("OfflineCardCollection").new(profileStore, transactionSession)
local music = require("OfflineMusicPreferences").new(profileStore, archive, transactionSession, selectedSlot)
local historicalMini1 = require("OfflineHistoricalMini1").new(profileStore, transactionSession, selectedSlot, now)
local historicalMini2 = require("OfflineHistoricalMini2").new(profileStore, transactionSession, selectedSlot, now)
local historicalMarket = require("OfflineHistoricalMarket").new(profileStore, transactionSession, selectedSlot, now)
local historicalRuntime = {}
local historicalMarketUI = require("OfflineHistoricalMarketUI").new(historicalMarket, net, historicalRuntime)
local historicalEntries = {
  require("OfflineHistoricalMini2UI").new(historicalMini2, net, transactionSession, historicalRuntime),
  require("OfflineHistoricalMini1UI").new(historicalMini1, net, transactionSession, historicalRuntime),
  historicalMarketUI,
}
local installHistoricalSettings = require("OfflineHistoricalMiniGameUI").install_settings
offline.installHistoricalMenu = function(window) installHistoricalSettings(window, historicalEntries) end
offline.installHistoricalMarketConfirmation = function(window)
  local ok, failure = pcall(historicalMarketUI.install_confirmation, window)
  if not ok then print("[Offline] 原兑换确认窗口保护加载失败：" .. tostring(failure)) end
end
energy.sync_time()
local shop = require("OfflineShop").new(profileStore, transactionSession)
offline.shop = shop
local purchase = require("OfflinePurchase").new(profileStore, transactionSession)
offline.purchase = purchase
purchase.initialize_profile()
offline.time = offlineTime
local tasks = require("OfflineTasks").new(profileStore, transactionSession)
offline.tasks = tasks
local supplies = require("OfflineSupplies").new(profileStore, transactionSession)
offline.supplies = supplies
local guild = require("OfflineGuild").new(profileStore)
offline.guild = guild
local exploration = require("OfflineExploration").new(profileStore, archive.active)
offline.exploration = exploration
exploration.initialize_profile()
local frost = require("OfflineFrost").new(profileStore, transactionSession)
offline.frost = frost
battle.frost = frost
frost.initialize_profile()
local dispatch = require("OfflineDispatch").new(profileStore, transactionSession)
offline.dispatch = dispatch
dispatch.initialize_profile()
local mail = require("OfflineMail").new(profileStore)
offline.mail = mail
mail.initialize_profile()
supplies.sync_time()
tasks.sync_time()
tasks.record_event(500, nil, 1)
local progress = require("OfflineProgress").new(profileStore, tasks)
offline.progress = progress
offline.itemsCacheRevision = profileStore.revision()

local function syncItemsCache()
  local revision = profileStore.revision()
  if revision == offline.itemsCacheRevision then
    return
  end
  local profile = profileStore.load()
  ActorData.SaveItemData({items = profile.items or {}, syncKey = profile.itemSyncKey or 0})
  UIMgr:SendBroadcastMessage(WindowMsgEnum.Common.E_MSG_ITEM_CHANGE)
  offline.itemsCacheRevision = revision
end

handlers.EnterGameReq = function(_msg)
  local profile = profileStore.load()
  local settings = profile.settings
  if settings == nil and archive.active then
    local enter = archive.load("EnterGameRsp")
    settings = enter and enter.data.settings
  end
  return {
    actorExist = true,
    actor = profile.actor,
    sysStamp = now(),
    svrVersion = "2.0.0",
    settings = settings or "",
    openSvrTime = profile.actor.createStamp
  }
end

handlers.GetActorInfoReq = function(_msg)
  return {actor = profileStore.load().actor}
end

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

local function archivedOrLocal(profile, responseName, field, dirty, fallback)
  if not profile[dirty] then
    local response = archive:response(responseName)
    if response then
      return response
    end
  end
  if profile[field] ~= nil then
    return clone(profile[field])
  end
  return clone(fallback)
end

handlers.GetItemsReq = function(_msg)
  local profile = profileStore.load()
  if profile.itemSyncKey ~= nil then
    return {items = profile.items or {}, syncKey = profile.itemSyncKey}
  end
  local response = archivedOrLocal(profile, "GetItemsRsp", "items", "itemsDirty", {})
  if response._offlineRawBody then
    return response
  end
  return {items = response, syncKey = 0}
end

handlers.GetAllCardsReq = function(_msg)
  local profile = profileStore.load()
  local response = archivedOrLocal(profile, "GetAllCardsRsp", "cards", "cardsDirty")
  if response then
    return response
  end
  return {cardList = profile.cardList or {}, syncKey = profile.cardSyncKey or 0}
end

handlers.GetAllBadgesReq = function(_msg)
  local profile = profileStore.load()
  local response = archivedOrLocal(profile, "GetAllBadgesRsp", "badges", "badgesDirty", {})
  if response._offlineRawBody then
    return response
  end
  return {badges = response, syncKey = profile.badgeSyncKey or 0}
end

handlers.GetCardAllTeamReq = function(_msg)
  local profile = profileStore.load()
  local response = archivedOrLocal(profile, "GetCardAllTeamRsp", "teams", "teamsDirty", {})
  if response._offlineRawBody then
    return response
  end
  return {teams = response}
end

handlers.GetStoryListReq = function(_msg)
  return music.read_story()
end

local function hasSceneType(types, wanted)
  for _, sceneType in ipairs(types or {}) do
    if sceneType == wanted then
      return true
    end
  end
  return false
end

handlers.GetSceneInfoReq = function(msg)
  if type(msg.sceneTypes) ~= "table" or #msg.sceneTypes == 0 then
    error("场景请求缺少类型")
  end
  local profile = profileStore.load()
  if not profile.sceneDirty then
    local response
    if #msg.sceneTypes == 1 and msg.sceneTypes[1] == 1 then
      response = archive:response("GetSceneInfoRsp")
    elseif #msg.sceneTypes == 2 and hasSceneType(msg.sceneTypes, 1) and hasSceneType(msg.sceneTypes, 2) then
      response = archive:response("GetSceneInfoHomeRsp")
    end
    if response then
      return response
    end
  end
  local sceneInfos = {}
  for _, sceneType in ipairs(msg.sceneTypes) do
    local found = false
    for _, info in ipairs(profile.sceneInfos or {}) do
      if info.sceneType == sceneType then
        table.insert(sceneInfos, info)
        found = true
        break
      end
    end
    if not found then
      error("本地存档缺少场景类型：" .. tostring(sceneType))
    end
  end
  return {sceneInfos = sceneInfos}
end

local chapterResponses = {
  [50000101] = "GetChapterStageRsp",
  [50000102] = "GetChapterStage50000102Rsp",
  [50000103] = "GetChapterStage50000103Rsp",
  [50000202] = "GetChapterStage50000202Rsp",
}

handlers.GetChapterStageReq = function(msg)
  if type(msg.chapterIds) ~= "table" or #msg.chapterIds == 0 then
    error("章节请求缺少 ID")
  end
  local profile = profileStore.load()
  if #msg.chapterIds == 1 and not profile.chapterDirty then
    local responseName = chapterResponses[msg.chapterIds[1]]
    local response = responseName and archive:response(responseName)
    if response then
      return response
    end
  end
  local sceneChapters = {}
  for _, chapterId in ipairs(msg.chapterIds) do
    local chapter = (profile.chapters or {})[chapterId] or (profile.chapters or {})[tostring(chapterId)]
    if chapter then
      table.insert(sceneChapters, clone(chapter))
    else
      local found = false
      for _, info in ipairs(profile.sceneInfos or {}) do
        if info.curChapterInfo and info.curChapterInfo.chapterId == chapterId then
          table.insert(sceneChapters, clone(info.curChapterInfo))
          found = true
          break
        end
      end
      if not found then
        error("本地存档缺少章节：" .. tostring(chapterId))
      end
    end
  end
  return {sceneChapters = sceneChapters}
end

handlers.GetLimitChallengeInfoReq = function(_msg)
  return {activityId = 0, passStages = {}, tasks = {}, startStamp = 0, endStamp = 0}
end

local function snapshotHandler(responseName, field, dirty, fallback)
  return function(_msg)
    return archivedOrLocal(profileStore.load(), responseName, field, dirty, fallback)
  end
end

local function listSnapshotHandler(responseName, field, dirty, wireField)
  return function(_msg)
    local response = archivedOrLocal(profileStore.load(), responseName, field, dirty, {})
    if response._offlineRawBody then
      return response
    end
    return {[wireField or field] = response}
  end
end

handlers.GetGuideProgressReq = listSnapshotHandler(
  "GetGuideProgressRsp", "finishedGuides", "guideDirty"
)

handlers.HeartBeatReq = function(_msg)
  local timestamp = now()
  return {
    maxResId = 0,
    sysStamp = timestamp,
    resVersion = 415,
    debug = false,
    loginDays = profileStore.load().actor.loginDays or 1,
    nextRreshDaySec = offlineTime.next_daily_reset(timestamp)
  }
end

handlers.GetCardClickedStoryEventsReq = function(_msg)
  local profile = profileStore.load()
  local dirty = profile.infosDirty == true and "infosDirty" or "storyEventsDirty"
  local response = archivedOrLocal(profile, "GetCardClickedStoryEventsRsp", "infos", dirty, {})
  if response._offlineRawBody then return response end
  return {infos = response}
end

handlers.GetAllFinishedPlotsReq = listSnapshotHandler(
  "GetAllFinishedPlotsRsp", "plotIdLst", "plotsDirty"
)

handlers.GetCommonTaskInfoReq = snapshotHandler("GetCommonTaskInfoRsp", "commonTask", "commonTaskDirty", {
  taskList = {}, dailyRewards = {}, totalRewards = {}, refreshStamp = 0
})

handlers.GetSupplyInfoReq = snapshotHandler("GetSupplyInfoRsp", "supply", "supplyDirty", {rewarded = {}})

handlers.GetActivityAllReq = snapshotHandler("GetActivityAllRsp", "activityAll", "activityDirty", {
  signInAct = {}, stageAct = {}, searchAct = {}, turnAct = {}, roundAct = {}, dropAct = {}
})

handlers.GetStoryMonsterListReq = snapshotHandler("GetStoryMonsterListRsp", "storyMonster", "storyMonsterDirty", {
  storyMonsterIds = {}, clickedStoryEventId = {}
})

handlers.CheckFeatureOpenReq = function(msg)
  local featureIds = msg.featureIds or {}
  return {
    featureIds = featureIds,
    openFeatureIds = archive.active and clone(featureIds) or {}
  }
end

handlers.BatchSyncResReq = function(_msg)
  return {}
end

handlers.OfflineReq = function(_msg)
  return {}
end

handlers.ReportOperateRecordReq = function(_msg)
  return {}
end

handlers.GetOperateRecordReq = function(_msg)
  return {records = {}}
end

handlers.GetCarnivalInfoReq = function(_msg)
  return {stageList = {}, rewardTragets = {}, closedStamp = 0, refreshStamp = 0}
end

handlers.GetPlantInfoReq = function(_msg)
  return {}
end

handlers.GetGachaInfoReq = snapshotHandler("GetGachaInfoRsp", "gachaInfo", "gachaDirty", {
  openList = {}, poolList = {}, dailyGachaCount = {}, totalGachaCount = {}, dailyFreeCount = {}
})

handlers.GetGachaRecordsReq = function(_msg)
  return {records = {}}
end

handlers.GetBattlePassInfoReq = function(_msg)
  return {info = {}}
end

handlers.GetAllCardFashionReq = listSnapshotHandler(
  "GetAllCardFashionRsp", "ownFashions", "fashionDirty"
)

handlers.GetAllShowFashionReq = listSnapshotHandler(
  "GetAllShowFashionRsp", "fashionIds", "showFashionDirty"
)

handlers.GetGiftInfoReq = function(_msg)
  return {gifts = {}, canRewards = {}}
end

handlers.GetAgreementInfoReq = function(_msg)
  return {curDay = 0, datas = {}}
end

handlers.PurchaseGetReq = function(_msg)
  return {limitRecord = {}, monthCardDay = {}, monthCardReward = {}, isBought = false}
end

handlers.GetPurchaseProductsReq = function(_msg)
  return {list = {}, shopLabels = {}}
end

handlers.GetAllRecommendImgReq = function(_msg)
  return {infos = {}}
end

handlers.GetTaskRefreshStampReq = function(_msg)
  return {refreshStamp = {}}
end

handlers.GetFriendsReq = function(_msg)
  return {}
end

handlers.GetEnergyRecoverInfoReq = function(_msg)
  return {info = {}}
end

handlers.GetSelfDetailInfoReq = function(_msg)
  local profile = profileStore.load()
  local detail
  if not profile.sceneDirty and not profile.selfDetailDirty then
    detail = archive:response("GetSelfDetailInfoRsp")
  end
  detail = detail or {
    currentStage = 50110102,
    winCount = 0,
    killMobCount = 0,
    hideResource = false,
    totalCardCount = #(profile.cardList or {}),
    displayCards = {},
    inGuild = false,
    guildName = "",
    city = ""
  }
  if detail._offlineRawBody then
    return detail
  end
  for key, value in pairs(profile.selfDetail or {}) do
    detail[key] = clone(value)
  end
  for _, scene in ipairs(profile.sceneInfos or {}) do
    if scene.sceneType == 1 and scene.currentStage then
      detail.currentStage = scene.currentStage
      break
    end
  end
  detail.totalCardCount = #(profile.cardList or {})
  return detail
end

handlers.ArenaGetAllReq = snapshotHandler("ArenaGetAllRsp", "arenaInfo", "arenaDirty", {
  rewardList = {}, seasonStat = 0, historyHighRank = 0
})

handlers.GetActorSignInReq = snapshotHandler("GetActorSignInRsp", "actorSignIn", "actorSignInDirty", {
  signStat = 0, isTodaySignIn = false, allDay = 0
})
handlers.GetManorInfoSimpleReq = snapshotHandler("GetManorInfoSimpleRsp", "manorSimple", "manorSimpleDirty", {})
handlers.GetShopInfoReq = listSnapshotHandler("GetShopInfoRsp", "shopList", "shopDirty")

for name, handler in pairs(battle.handlers) do
  if name ~= "GetSceneInfoReq" then
    handlers[name] = handler
  end
end
for name, handler in pairs(team.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(growth.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(energy.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(shop.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(purchase.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(tasks.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(badges.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(gacha.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(supplies.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(guild.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(expedition.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(exploration.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(frost.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(dispatch.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(mail.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(actor.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(seals.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(bag.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(chapterRewards.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(collection.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(music.handlers) do
  handlers[name] = handler
end
local otherStageTaskReward = handlers.ActivityStageTaskRewardReq
for name, handler in pairs(historicalMini2.handlers) do
  handlers[name] = handler
end
for name, handler in pairs(historicalMarket.handlers) do
  handlers[name] = handler
end
local getGachaInfo = handlers.GetGachaInfoReq
handlers.GetGachaInfoReq = function(msg)
  local response = getGachaInfo(msg)
  if not offline.gachaNoticeShown and FloatTipsUtil and FloatTipsUtil.ShowWarnTips then
    FloatTipsUtil.ShowWarnTips("新招募出卡待核对，概率与记录可查看")
    offline.gachaNoticeShown = true
  end
  return response
end

local function trace(stage, name)
  local file = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_trace.txt", "a")
  if file then
    file:write(stage .. " " .. tostring(name) .. "\n")
    file:close()
  end
end

local function prepareGachaCardCacheRestore(response)
  if type(CardData) ~= "table" or type(CardData.GetCardDataByUid) ~= "function"
      or type(CardData.SaveOneFashion) ~= "function" then
    error("原客户端缺少新卡缓存接口")
  end
  local profile = profileStore.load()
  local added = {}
  for _, drop in ipairs(response.drops or {}) do
    local tuple = drop.item
    if drop.isNew == true and type(tuple) == "table" and tuple.tupleType == 2 then
      for _, card in ipairs(profile.cardList or {}) do
        if card.cardUid == tuple.uid and card.cardId == tuple.itemId
            and not CardData.GetCardDataByUid(card.cardUid) then
          table.insert(added, card)
          break
        end
      end
    end
  end
  if #added == 0 then
    return
  end
  local command = assert(Proto.MsgIdByName.CardUpdateNotify, "原客户端缺少 CardUpdateNotify 命令")
  local body = pb.encode("CardUpdateNotify", {
    addCardList = added,
    delCardUidList = {},
    syncKey = profile.cardSyncKey or 0,
  })
  assert(type(body) == "string" and #body > 0, "招募角色通知正文编码失败")
  local envelope = pb.encode("Msg", {
    head = {cmd = command, sequence = 0, retCode = 0},
    body = body,
  })
  assert(type(envelope) == "string" and #envelope > 0, "招募角色通知封包失败")
  return function()
    net.LuaMsgDispatcher(command, envelope)
    for _, card in ipairs(added) do
      CardData.SaveOneFashion(card.fashionId)
    end
    trace("notify", "CardUpdateNotify:" .. tostring(#added))
  end
end

local function warnOfflineUnavailable(reason)
  LeanTween.delayedCall(0.002, function()
    if FloatTipsUtil and FloatTipsUtil.ShowWarnTips then
      FloatTipsUtil.ShowWarnTips(reason)
    end
  end)
end

local function offlineActorBattleFields(current)
  local ids, big = require("OfflineSeals").battle_fields(current)
  return {allSealIds = ids, sealBigAttrs = big,
    handBookGrowId = current.actor.activeHandBookGrowId or 0, attrItemIds = current.actor.attrItemIds or {}}
end

local arena = require("OfflineArena").new({
  store = profileStore, slot = selectedSlot, session = transactionSession,
  config = function(id, name) return TableData.GetConfig(id, name) end,
  buildUnit = offlineBattle.build_unit, randomSeeds = offlineBattle.random_seeds, now = now,
  actorFields = offlineActorBattleFields,
})
local arenaUI = require("OfflineArenaUI").new(arena)
local function arenaClock()
  return CS.UnityEngine.Time.realtimeSinceStartup
end
local arenaTransport = require("OfflineArenaTransport").new({
  arena = arena, ui = arenaUI, net = net, pb = pb, proto = Proto,
  clock = arenaClock, trace = trace, warn = warnOfflineUnavailable,
  updates = function() return UpdateManager end,
  waiter = function() return require("MsgWaiter") end,
  defer = function(callback) LeanTween.delayedCall(0.001, callback) end,
  new_solver = function()
    local root = CS.UnityEngine.Application.persistentDataPath .. "/StarfallOffline/arena-assets/134405862109014364/"
    return require("OfflineArenaSolver").new({clock = arenaClock, read_module = function(name)
      local file = io.open(root .. name .. ".lua", "rb")
      if not file then return end
      local bytes = file:read("a")
      file:close()
      return bytes
    end})
  end,
})
arenaUI.cancel = arenaTransport.cancel
offline.installArenaUI = function(name, window)
  local ok, failure = pcall(arenaUI.install, name, window)
  if not ok then
    arenaUI.leave("原竞技窗口接口不可用")
    trace("arenaUIError", name .. ":" .. tostring(failure))
    warnOfflineUnavailable("原竞技窗口接口不可用：" .. name)
  end
end

local worldBossTransport
do
  local WorldBoss = require("OfflineWorldBoss")
  local boss = WorldBoss.new({
    store = profileStore, slot = selectedSlot, session = transactionSession,
    config = function(id, name) return TableData.GetConfig(id, name) end,
    buildUnit = offlineBattle.build_unit, randomSeeds = offlineBattle.random_seeds, now = now,
    actorFields = offlineActorBattleFields,
  })
  local ui
  local function cachedProjection()
    local info = boss.info()
    if WorldBossData then
      WorldBossData.SetScheduleInfo(info.schedule)
      WorldBossData.SetChallengeInfo(info.Info)
      if WorldBossMgr then WorldBossMgr.ClearPlayerRankCache() else WorldBossData.ClearPlayerRankLst() end
      local page = boss.rank(0)
      WorldBossData.SetPlayerRankData(page.totalRank, 0, page.rankList)
      WorldBossData.SetPlayerRank(0, 0)
    end
    local activities = ScheduleData and ScheduleData.GetInfo()
    if activities then activities.worldBoss = info end
  end

  local function uiInstance()
    if not ui then
      ui = require("OfflineWorldBossUI").new(boss, cachedProjection, warnOfflineUnavailable)
    end
    return ui
  end

  offline.installWorldBossUI = function(name, window)
    if name == "WorldBossData" then
      -- The require wrapper runs before the caller assigns the original global.
      local info = boss.info()
      if not window.GetScheduleInfo() then
        window.SetScheduleInfo(info.schedule)
        window.SetChallengeInfo(info.Info)
      end
      return
    end
    local ok, failure = pcall(function() uiInstance().install(name, window) end)
    if not ok then
      trace("worldBossUIError", name .. ":" .. tostring(failure))
      warnOfflineUnavailable("原世界 BOSS 窗口接口不可用：" .. name)
    end
  end

  local reads = {
    GetWorldBossScheduleReq = boss.schedule,
    GetWorldBossAllInfoReq = boss.info,
    GetWorldBossRankReq = function(msg) return boss.rank(msg.startIndex or 0) end,
    GetStagePrepareInfoReq = boss.formation,
  }
  handlers.GetFeatureScheduleReq = function()
    return {buffStage = frost.get_info(), worldBoss = boss.info()}
  end
  local support = require("OfflineBattleSupport")
  local activeSeq
  local guardedSettlement
  local function protectOriginalSettlement()
    local original = BattleService and BattleService.DealChallengeStageRsp
    if original and original ~= guardedSettlement then
      local adventure = setmetatable({UpdateChallengeStageData = function(result)
        if result.sceneType ~= WorldBoss.SCENE then return AdventureMgr.UpdateChallengeStageData(result) end
      end}, {__index = function(_, key) return AdventureMgr[key] end})
      require("OfflineHistoricalMiniGameUI").override_environment(original, {AdventureMgr = adventure}, _G)
      guardedSettlement = original
    end
  end
  local function handles(name, msg)
    if name == "GetStagePrepareInfoReq" or name == "PrepareBattleReq" then
      return msg.sceneType == WorldBoss.SCENE or msg.prepareStoreSceneType == WorldBoss.SCENE
    end
    if name == "ChallengeStageReq" then
      local init = type(msg.battleData) == "table" and msg.battleData.initData
      return msg.sceneType == WorldBoss.SCENE or type(init) == "table" and init.sceneType == WorldBoss.SCENE
    end
    if name == "SaveStagePrepareInfoReq" then return msg.prepareStoreSceneType == WorldBoss.SCENE end
    return reads[name] ~= nil or name == "FetchWorldBossDailyRewardReq"
  end

  local function handle(name, msg, head, encodeError)
    local responseId = Proto.MsgIdByName[name] + 100000
    local responseName = Proto.MsgNameByID[responseId]
    local waiter = require("MsgWaiter")
    local owner = ui and ui.capture(name)
    local function waiting()
      for _, entry in ipairs(waiter.waitMsgTable) do
        if entry.sequence == head.sequence and entry.sendMsgName == name then return true end
      end
      return false
    end
    local function release(code)
      if waiting() then return waiter.ReceiveMsg(responseId, head.sequence, code) end
    end
    local function envelope(body)
      local bytes = support.checked_encode(pb, responseName, body, name == "SaveStagePrepareInfoReq", "世界 BOSS")
      return support.checked_encode(pb, "Msg",
        {head = {cmd = responseId, sequence = head.sequence, retCode = 0}, body = bytes}, false, "世界 BOSS")
    end
    local function replay(bytes)
      local _, callback = release(0)
      if callback then callback(pb.decode(responseName, pb.decode("Msg", bytes).body)) end
    end
    LeanTween.delayedCall(0.001, function()
      if not waiting() then return end
      if owner and not ui.current(owner) then
        release(-1000)
        return
      end
      local ok, failure = pcall(function()
        assert(not encodeError, "世界 BOSS 请求无法编码")
        if name == "FetchWorldBossDailyRewardReq" then error(WorldBoss.DEFERRED, 0) end
        local bytes
        if name == "PrepareBattleReq" then
          local seq, retired
          bytes, seq, retired = boss.prepare(msg, head.sequence, owner and owner.id or 0, envelope)
          if retired or activeSeq == seq then replay(bytes); return end
          net.LuaMsgDispatcher(responseId, bytes)
          activeSeq = seq
          trace("worldBossPrepare", "seq=" .. seq .. " stage=" .. msg.stageId)
          return
        elseif name == "SaveStagePrepareInfoReq" then
          bytes = boss.save_formation(msg, envelope)
        elseif name == "ChallengeStageReq" then
          local recovered, abortReason, size
          bytes, recovered, abortReason, size = boss.settle(msg, envelope, pb, activeSeq)
          if abortReason then
            release(-1000)
            activeSeq = nil
            if BattleMgr and BattleMgr.CloseBattle then BattleMgr.CloseBattle() end
            warnOfflineUnavailable(abortReason)
            return
          end
          cachedProjection()
          if size then trace("worldBossResult", ("seq=%d frame=%d damage=%d bytes=%d")
            :format(msg.seqId, msg.battleData.totalFrame, msg.battleData.totalDamage, size)) end
          if recovered and activeSeq ~= msg.seqId then replay(bytes); return end
          protectOriginalSettlement()
          net.LuaMsgDispatcher(responseId, bytes)
          activeSeq = nil
          return
        else
          bytes = envelope(reads[name](msg))
        end
        net.LuaMsgDispatcher(responseId, bytes)
      end)
      if not ok then
        local _, _, errorCallback = release(-1000)
        if errorCallback then errorCallback(-1000) end
        if owner then ui.request_failed(owner) end
        trace("worldBossUnavailable", name .. ":" .. tostring(failure))
        warnOfflineUnavailable(tostring(failure))
      end
    end)
  end
  worldBossTransport = {handles = handles, handle = handle}
end

local function foregroundExpeditionWindow()
  local config = WinResConfig and WinResConfig.ExpeditionWindow
  if config and UIMgr:IsWindowOpen(config.name) and UIMgr:GetTopWindow() == config.name then
    return UIMgr:GetWindow(config.name), config.name
  end
end

local readOnlyGachaRequests = {DoGachaReq = true, GetGachaInfoReq = true, GetGachaRecordsReq = true}

local function historicalRequest(name, msg)
  return historicalMarket.handlers[name] ~= nil or historicalMini2.handlers[name] ~= nil
    and (name ~= "ActivityStageTaskRewardReq" or historicalMini1.owns_task(msg) or historicalMini2.owns_task(msg))
end

local function buildResponse(sendMsgName, msg, head, responseId, responseName, historyContext)
  local handler = handlers[sendMsgName]
  local historyRequest = historicalRequest(sendMsgName, msg)
  if sendMsgName == "ActivityStageTaskRewardReq" and (not historyRequest or not historyContext) then
    handler = otherStageTaskReward
    historyRequest = false
  elseif historyContext then
    handler = historyContext.domain.handlers[sendMsgName]
  end
  local readOnlyGacha = readOnlyGachaRequests[sendMsgName]
  local collectionRequest = collection.handlers[sendMsgName] ~= nil
  local musicRequest = sendMsgName == "GetStoryListReq" or music.handlers[sendMsgName] ~= nil
  local retCode = 0
  local response, expeditionRefusal
  local function disable(reason)
    retCode = -1000
    trace("disabled", sendMsgName .. ":" .. reason)
    if sendMsgName == "GetExpeditionInfoReq" then
      expeditionRefusal = reason
    else
      warnOfflineUnavailable(reason)
    end
  end
  local function encodeEnvelope(body)
    local envelope = pb.encode("Msg", {
      head = {cmd = responseId, sequence = head.sequence, retCode = retCode},
      body = body
    })
    trace("encoded", responseName)
    return envelope
  end
  if handler then
    local collectionApplied, historyApplied
    local ok, result, battleReplay = pcall(function()
      if handler == battle.handlers.PrepareBattleReq or handler == battle.handlers.ChallengeStageReq then
        -- The battle handlers perform their read-only checks before starting the energy clock.
        return handler(msg, head, energy.sync_time)
      end
      if expedition.handlers[sendMsgName] == handler
            or (handler == battle.handlers.GetStagePrepareInfoReq and expedition.is_scene(msg.sceneType)) then
        return handler(msg, head)
      end
      if collectionRequest then
        local response
        response, collectionApplied = handler(msg, head)
        return response
      end
      if historyRequest then
        local response
        response, historyApplied = handler(msg, head, historyContext)
        return response
      end
      if musicRequest or sendMsgName == "GetFeatureScheduleReq" then return handler(msg, head) end
      -- These handlers own their complete transaction, including time for medicines.
      -- A rejected or replayed request must not save an independent energy update.
      if seals.handlers[sendMsgName] ~= handler and bag.handlers[sendMsgName] ~= handler
          and chapterRewards.handlers[sendMsgName] ~= handler
          and badges.handlers.LevelupBadgeReq ~= handler
          and not readOnlyGacha then energy.sync_time() end
      local result = handler(msg, head)
      return result
    end)
    trace("handler", sendMsgName .. ":" .. tostring(ok))
    if ok and sendMsgName == "DoGachaReq" and responseName
        and type(result) == "table" and not result._offlineDisabledReason then
      -- Finish both encodings before the old receipt can change the runtime cache.
      local prepared, envelope, restoreCache = pcall(function()
        local body = pb.encode(responseName, result)
        assert(type(body) == "string" and #body > 0, "招募回执正文编码失败")
        local reply = encodeEnvelope(body)
        assert(type(reply) == "string" and #reply > 0, "招募回执封包失败")
        return reply, prepareGachaCardCacheRestore(result)
      end)
      if prepared then
        if restoreCache then restoreCache() end
        return envelope
      end
      trace("gachaReplayError", envelope)
      result = {_offlineDisabledReason = gacha.invalidReceiptReason}
    end
    if ok and type(result) == "table" and result._offlineDisabledReason then
      disable(result._offlineDisabledReason)
      response = {}
    elseif ok and collectionRequest then
      response = result
      if collectionApplied and sendMsgName == "FetchHandBookRewardReq" then syncItemsCache() end
    elseif ok and historyRequest then
      response = result
      if sendMsgName == "ActivityPlayMiniGameReq" then
        historyContext.ui.committed(historyContext)
      elseif historyApplied then
        syncItemsCache()
      end
    elseif ok and battleReplay then
      response = result
    elseif ok and (readOnlyGacha or musicRequest) then
      response = result
    elseif ok then
      response = result
      local progressOk, progressError = pcall(progress.record, sendMsgName, msg, response, head)
      if not progressOk then
        offline.progressErrors = offline.progressErrors or {}
        table.insert(offline.progressErrors, {request = sendMsgName, error = tostring(progressError)})
        trace("progressError", progressError)
      end
      if sendMsgName ~= "SyncItemsReq" then
        syncItemsCache()
      end
    else
      retCode = -1
      response = {}
      offline.handlerErrors = offline.handlerErrors or {}
      table.insert(offline.handlerErrors, {request = sendMsgName, error = tostring(result)})
      trace("handlerError", result)
      print("[Offline] 请求处理失败：" .. tostring(sendMsgName) .. "：" .. tostring(result))
    end
  else
    retCode = -1000
    response = {}
    table.insert(offline.unimplemented, sendMsgName)
    trace("unimplemented", sendMsgName)
    print("[Offline] 未实现请求：" .. tostring(sendMsgName))
    warnOfflineUnavailable("离线功能尚未实现：" .. tostring(sendMsgName))
  end
  if not responseName then
    print("[Offline] 响应消息未登记：" .. tostring(sendMsgName))
    return
  end
  local function encode(body)
    local responseBody = type(body) == "table" and body._offlineRawBody or nil
    if responseBody == nil then responseBody = pb.encode(responseName, body) end
    return encodeEnvelope(responseBody)
  end
  local read = retCode == 0 and (seals.delivery_reader(sendMsgName, response)
    or collection.delivery_reader(sendMsgName) or music.delivery_reader(sendMsgName)
    or historyContext and historyContext.ui.delivery_reader and historyContext.ui.delivery_reader(sendMsgName, response))
  if read then
    return nil, function()
      local current = read()
      if musicRequest and current._offlineDisabledReason then
        disable(current._offlineDisabledReason)
        current = {}
      end
      return encode(current)
    end
  end
  return encode(response), nil, expeditionRefusal
end

local function queueResponse(sendMsgName, msg, head, historyContext, expeditionWindow)
  local responseId = Proto.MsgIdByName[sendMsgName] + 100000
  local responseName = Proto.MsgNameByID[responseId]
  trace("queue", responseName or "nil")
  -- These reads replace client caches. Read immediately before delivery.
  local cacheRead = sendMsgName == "GetItemsReq" or sendMsgName == "SyncItemsReq"
    or sendMsgName == "GetCardClickedStoryEventsReq" or sendMsgName == "ActivityGetMiniGameReq"
    or sendMsgName == "GetStoryListReq" or sendMsgName == "GetFeatureScheduleReq"
  local envelope, encodeLatest, expeditionRefusal
  if not cacheRead then
    envelope, encodeLatest, expeditionRefusal =
      buildResponse(sendMsgName, msg, head, responseId, responseName, historyContext)
    if not envelope and not encodeLatest then return end
  end
  LeanTween.delayedCall(0.001, function()
    if sendMsgName == "ArenaGetAllReq" and arenaUI.scope() then
      arenaTransport.release(sendMsgName, head.sequence)
      return
    end
    if historyContext and not historyContext.ui.current(historyContext) then
      require("MsgWaiter").ReceiveMsg(responseId, head.sequence, ProtoEnum.RET_CODE.RC_ACTIVITY_NOT_EXIST)
      if historyContext.ui.discard then historyContext.ui.discard(historyContext) end
      return
    end
    if cacheRead then
      envelope = buildResponse(sendMsgName, msg, head, responseId, responseName, historyContext)
      if not envelope then return end
    elseif encodeLatest then
      envelope = encodeLatest()
    end
    trace("dispatch", responseName)
    if historyContext then
      if historyContext.ui.dispatch(historyContext, responseId, responseName, envelope) == false then
        require("MsgWaiter").ReceiveMsg(responseId, head.sequence, ProtoEnum.RET_CODE.RC_ACTIVITY_NOT_EXIST)
      end
    else
      net.LuaMsgDispatcher(responseId, envelope)
    end
    if expeditionRefusal then
      -- Let the original dispatcher release the waiting layer before closing the expedition.
      local currentWindow, windowName = foregroundExpeditionWindow()
      if expeditionWindow and currentWindow == expeditionWindow then
        UIMgr:CloseWindow(windowName)
      end
      warnOfflineUnavailable(expeditionRefusal)
    end
  end)
  trace("scheduled", responseName)
end

local hookedSealMgr
local function installSealWearHook()
  local manager, data = SealMgr, SealData
  if not manager or not data or manager == hookedSealMgr then return end
  local equip = manager.EquipSeal
  manager.EquipSeal = function(job, sealId, callback)
    local read = data.GetEquippedSealsInfoByJob
    -- The original manager edits the returned row to build its request synchronously.
    data.GetEquippedSealsInfoByJob = function(readJob)
      data.GetEquippedSealsInfoByJob = read
      return clone(read(readJob))
    end
    local ok, result = pcall(equip, job, sealId, callback)
    data.GetEquippedSealsInfoByJob = read
    if not ok then error(result, 0) end
    return result
  end
  hookedSealMgr = manager
end

local function localSend(sendMsgName, msg, rspCallback, errorCallback, msgSequence, isResend)
  trace("send", sendMsgName)
  if sendMsgName == "GetSealWearInfoReq" then
    -- ActorMgr loads the original SealScriptList before making this initial request.
    installSealWearHook()
    local window = package.loaded.SealWindow
    if window and not window._offlineSealUI then require("OfflineSealUI").install(window) end
  end
  msg = msg or {}
  local musicWrite = music.handlers[sendMsgName] ~= nil
  local musicRequest = musicWrite or sendMsgName == "GetStoryListReq"
  local marketWrite = historicalMarket.handlers[sendMsgName] ~= nil
  local arenaRequest = arenaTransport.handles(sendMsgName, msg)
  local worldBossRequest = worldBossTransport.handles(sendMsgName, msg)
  local requestBody, scopedEncodeError
  if arenaRequest or worldBossRequest then
    local encoded
    encoded, requestBody = pcall(pb.encode, sendMsgName, msg)
    if not encoded or type(requestBody) ~= "string" then
      requestBody, scopedEncodeError = "", true
    end
  elseif not (musicWrite or marketWrite) then
    requestBody = pb.encode(sendMsgName, msg)
  end
  local msgId = Proto.MsgIdByName[sendMsgName]
  if not msgId then
    print("[Offline] 未知请求：" .. tostring(sendMsgName))
    return
  end
  local head = {cmd = msgId, resend = isResend}
  if msgSequence or ((musicRequest or marketWrite) and msgSequence ~= nil) then
    head.sequence = msgSequence
  else
    head.sequence = net.msgSequence
    net.msgSequence = net.msgSequence + 1
  end
  if musicRequest then
    local sequence = music.sequence_id(head.sequence)
    if not sequence then
      warnOfflineUnavailable("音乐请求序号无效")
      return
    end
    head.sequence = sequence
  end
  -- Invalid local writes still release the original waiter with a refusal.
  -- Keep malformed scalar fields out of the native protobuf encoder.
  if musicWrite then
    local soundId, opType = music.request_values(sendMsgName, msg)
    local wireMsg = soundId and {soundId = soundId, opType = opType} or {}
    requestBody = pb.encode(sendMsgName, wireMsg)
  elseif marketWrite then
    local gridId, buyCount = historicalMarket.request_values(msg)
    requestBody = pb.encode(sendMsgName, {gridId = gridId, buyCount = buyCount})
  end
  local historyContext
  if historicalRequest(sendMsgName, msg) then
    local seq = type(head.sequence) == "number" and math.tointeger(head.sequence)
    if not seq or seq < 0 or seq > 0xffffffff then
      warnOfflineUnavailable(marketWrite and "集市请求序号无效" or "小游戏请求序号无效")
      return
    end
    head.sequence = seq
    for _, entry in ipairs(historicalEntries) do
      historyContext = entry.capture(sendMsgName, msg, seq)
      if historyContext then break end
    end
  end
  if msgId > 10000 and msgId < 10099 then
    ld("Guild", function()
      head.serviceId = GuildMgr.GetServiceId()
    end)
  end
  msgSequence = head.sequence
  offline.lastRequest = pb.encode("Msg", {head = head, body = requestBody})
  local waitMsgName = Proto.MsgNameByID[msgId + 100000]
  local expeditionWindow
  if sendMsgName == "GetExpeditionInfoReq" and not isResend then
    expeditionWindow = foregroundExpeditionWindow()
  end
  if sendMsgName == Proto.MsgName.HeartBeatReq
      or sendMsgName == Proto.MsgName.ClientAbnormalReportReq
      or sendMsgName == Proto.MsgName.GetGuildWarInBattleCountReq
      or sendMsgName == Proto.MsgName.GetGuildWarAllInfoReq and nil == rspCallback then
  else
    MsgWaiter(waitMsgName, sendMsgName, function()
      localSend(sendMsgName, msg, rspCallback, errorCallback, msgSequence, true)
    end, head.sequence, collection.client_callback(sendMsgName, msg, rspCallback), errorCallback)
  end
  if worldBossRequest then
    worldBossTransport.handle(sendMsgName, msg, head, scopedEncodeError)
    return
  end
  if arenaRequest then
    arenaTransport.handle(sendMsgName, msg, head, scopedEncodeError)
    return
  end
  queueResponse(sendMsgName, msg, head, historyContext, expeditionWindow)
end

function offline.startLogin()
  local timestamp = now()
  LoginData.ClearData()
  LoginData.SetSeverTime(timestamp)
  LoginData.SetSeverVersion("2.0.0")
  LoginData.SetTimeScale(1)
  LoginData.SetRefreshDaySec(offlineTime.next_daily_reset(timestamp))
  LoginData.SaveTimezoneOffset(0)
  LoginData.SaveLoginData({openId = "offline-local", token = "offline-token"})
  if GuideMgr then
    GuideMgr.jumpNewHand = true
  end
  LoginMgr.InitLoginStatus()
  LoginMgr.ConnectLoginServer()
end

local function install()
  if offline.installed then
    return
  end
  offline.installed = true
  trace("archive", archive.available)
  trace("profileSlot", selectedSlot)
  offline.originalSend = net.Send
  offline.originalConnectLoginServer = LoginMgr.ConnectLoginServer
  offline.originalLoginAnimationEnd = loginWindow.OnShowAnimationEnd
  offline.originalDealEnterGameRsp = LoginService.DealEnterGameRsp
  if offline.originalDealEnterGameRsp then
    LoginService.DealEnterGameRsp = function(msg)
      trace("enterGameRsp", msg.actorExist)
      return offline.originalDealEnterGameRsp(msg)
    end
  end
  offline.originalEnterHome = ActorMgr.EnterHome
  if offline.originalEnterHome then
    ActorMgr.EnterHome = function(...)
      trace("enterHome", "")
      return offline.originalEnterHome(...)
    end
  end
  net.Send = localSend
  local returnToLogin = LoginMgr.ReturnToLogin
  if returnToLogin then
    LoginMgr.ReturnToLogin = function(...)
      arenaUI.leave("当前离线会话已退出")
      return returnToLogin(...)
    end
  end
  LoginMgr.ConnectLoginServer = function()
    local waiter = require("MsgWaiter")
    waiter.HideWaitingWindow()
    LoginMgr.canTouch = true
    net.OnConnected()
  end
  loginWindow.OnShowAnimationEnd = function()
    LoginMgr.canTouch = true
    offline.startLogin()
  end
  LoginData.SaveLoginData({openId = "offline-local", token = "offline-token"})
  print("[Offline] 本地登录与回包适配已启用")
end

install()
return offline
