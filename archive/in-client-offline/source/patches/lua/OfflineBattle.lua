local fixture = require("OfflineBattleFixture")
local seals = require("OfflineSeals")
local expedition = require("OfflineExpedition")

local M = {}
local MAX_HP_ATTR = 40000102
local ACTOR_EXP_ITEM = 21000005
local PREPARE_STORE_COMMON = 10000
local DEFAULT_LIMIT_FRAME = 5400
local RANDOM_SEED_COUNT = 4096
local SUPPORTED_STAGE_TYPES = {[1] = true, [2] = true}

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

local function mapGet(map, key)
  if not map then
    return nil
  end
  return map[key] or map[tostring(key)]
end

local function normalizeUid(value)
  if type(value) == "number" then
    local integer = math.tointeger(value)
    if not integer then
      return nil
    end
    return string.format("%d", integer)
  end
  if type(value) == "string" then
    return value:match("^(%d+)$")
  end
  return nil
end

local function findCardByUid(profile, uid)
  local wanted = normalizeUid(uid)
  if not wanted then
    return nil
  end
  for _, card in ipairs(profile.cardList or {}) do
    if normalizeUid(card.cardUid) == wanted then
      return card
    end
  end
  return nil
end

local function defaultFashionId(cardId)
  local config = TableData.GetConfig(cardId, "BaseCard")
  if not config or not config.fashion_id then
    error("卡牌缺少默认时装：" .. tostring(cardId))
  end
  return config.fashion_id
end

local function cardJob(cardId)
  local config = TableData.GetConfig(cardId, "BaseCard")
  return config and config.type or 0
end

local function defaultCard(unit, uin)
  return {
    cardUid = unit.uid,
    uin = uin,
    cardId = unit.id,
    level = unit.level,
    quality = unit.quality,
    grade = unit.grade or unit.star or 0,
    power = 0,
    exp = 0,
    skill2Level = clone(unit.skill2Level or {}),
    gradeUpSkills = {},
    attributes = {},
    fashionId = unit.fashionId or unit.fashion_id or defaultFashionId(unit.id),
    ownFashionIds = {},
    wearBadgeUids = {},
    badgeSuitIds = clone(unit.badgeSuitIds or {}),
    badgeAttributes = clone(unit.badgeAttributes or {}),
    badgeId2Levels = {},
    focus = false,
    handBookReward = false
  }
end

local function parseTuple(text)
  local tupleType, itemId, count = text:match("^(%d+):(%d+):(%d+)$")
  if not tupleType then
    error("无法解析关卡数值：" .. tostring(text))
  end
  return {tupleType = tonumber(tupleType), itemId = tonumber(itemId), count = tonumber(count)}
end

local function generateRandomSeeds(seqId)
  local seeds = {}
  local x = (1103515245 * (seqId or 1) + 12345) % 2147483648
  for index = 1, RANDOM_SEED_COUNT do
    x = (1103515245 * x + 12345) % 2147483648
    seeds[index] = (x % 10000) + 1
  end
  return seeds
end

local function findScene(profile, sceneType)
  for _, info in ipairs(profile.sceneInfos or {}) do
    if info.sceneType == sceneType then
      return info
    end
  end
  return nil
end

local function requireStageScene(stage, sceneType)
  if type(stage.chapter_type) ~= "number" or stage.chapter_type ~= sceneType then
    error("关卡不属于请求场景：" .. tostring(stage.id) .. "，配置场景=" .. tostring(stage.chapter_type)
      .. "，请求场景=" .. tostring(sceneType))
  end
end

local function unavailableDrops(stage)
  local normal = stage.drop_reward and stage.drop_reward[1]
  local activity = stage.drop_reward_activity and stage.drop_reward_activity[1]
  if normal then
    return {_offlineDisabledReason = "缺普通掉落组" .. normal .. "分配表"}
  elseif activity then
    return {_offlineDisabledReason = "缺活动掉落组" .. activity .. "分配表"}
  end
end

local function settledBattleResult(profile, seqId)
  local result = mapGet(profile.battleResults, seqId)
  if result then return result end
  local battleReceipt = mapGet(profile.processed_battles, seqId)
  local receipt = mapGet(profile.processed_transactions, "battle:" .. tostring(seqId))
  result = type(battleReceipt) == "table" and battleReceipt.result
    or type(receipt) == "table" and receipt.result
  if result then return result end
  if battleReceipt or receipt then
    error("重复结算缺少首次结果：" .. tostring(seqId))
  end
end

local function supportedMonsterGroupId(stage)
  if stage.type ~= nil and not SUPPORTED_STAGE_TYPES[stage.type] then
    error("离线战斗暂不支持该类型关卡：" .. tostring(stage.id) .. "（type=" .. tostring(stage.type) .. "）")
  end
  local groupId = stage.monster_group_list and stage.monster_group_list[1]
  if stage.type ~= nil and (type(groupId) ~= "number" or groupId == 0) then
    error("离线战斗关卡缺少怪物组配置：" .. tostring(stage.id))
  end
  return groupId
end

local function buildLeftUnit(card, pos, profile, actorLeft)
  local attributes = CardData.CalculatorCardAttr(card, {
    allSealIds = actorLeft.allSealIds,
    sealBigAttrs = actorLeft.sealBigAttrs,
    handBookGrowId = actorLeft.handBookGrowId,
    attrItemIds = actorLeft.attrItemIds
  })
  local maxHp = attributes[MAX_HP_ATTR]
  if not maxHp or maxHp <= 0 then
    error("战斗单位缺少有效最大生命：" .. tostring(card.cardUid))
  end
  local skills = {}
  for skillId, level in pairs(card.skill2Level or {}) do
    table.insert(skills, {skillId = tonumber(skillId), level = level})
  end
  table.sort(skills, function(a, b) return a.skillId < b.skillId end)
  local fashionId = card.fashionId
  if not fashionId or fashionId == 0 then
    fashionId = defaultFashionId(card.cardId)
  end
  return {
    uid = tonumber(card.cardUid) or card.cardUid,
    uin = profile.actor.uin,
    id = card.cardId,
    pos = pos,
    level = card.level,
    quality = card.quality,
    grade = card.grade,
    fashionId = fashionId,
    skillLevels = skills,
    hp = maxHp,
    maxHp = maxHp,
    badgeSuitIds = clone(card.badgeSuitIds or {}),
    badgeAttributes = clone(card.badgeAttributes or {})
  }
end

M.build_unit = buildLeftUnit
M.random_seeds = generateRandomSeeds

local function resolveFormation(profile, msg)
  local formation = mapGet(profile.prepare, msg.prepareStoreSceneType or PREPARE_STORE_COMMON)
  local positions = msg.cardUid2Pos
  if positions == nil and formation then
    positions = formation.cardUid2Pos
  end
  if type(positions) ~= "table" then
    error("离线战斗缺少编队站位")
  end
  local entries = {}
  for uid, pos in pairs(positions) do
    local numericUid = tonumber(uid)
    if not numericUid or type(pos) ~= "number" then
      error("编队站位无效：" .. tostring(uid))
    end
    table.insert(entries, {uid = numericUid, pos = pos})
  end
  if #entries == 0 then
    error("离线战斗编队为空")
  end
  table.sort(entries, function(a, b)
    if a.pos ~= b.pos then
      return a.pos < b.pos
    end
    return a.uid < b.uid
  end)
  return formation, entries
end

local function isStaleFixtureFormation(profile, prepareInfo)
  local hasEntry = false
  for uid in pairs(prepareInfo.cardUid2Pos or {}) do
    hasEntry = true
    if findCardByUid(profile, uid) then
      return false
    end
  end
  return hasEntry
end

local function mainlinePassed(scene, stage)
  if not scene or scene.sceneType ~= 1 or type(scene.currentChapter) ~= "number" or type(scene.currentStage) ~= "number" then
    return false
  end
  if stage.chapter_id < scene.currentChapter then
    return true
  end
  return stage.chapter_id == scene.currentChapter and (stage.id < scene.currentStage or scene.currentStage == 0)
end

local function saveChapterStage(scene, stageInfo, openStageId)
  if scene.currentChapter ~= stageInfo.chapterId then
    return
  end
  local chapter = scene.curChapterInfo or {
    chapterId = stageInfo.chapterId,
    stages = {},
    stageOpenProgress = openStageId or scene.currentStage or 0
  }
  scene.curChapterInfo = chapter
  chapter.stages = chapter.stages or {}
  if chapter.stages[stageInfo.stageId] then
    chapter.stages[stageInfo.stageId] = clone(stageInfo)
  else
    local replaced = false
    for index, info in ipairs(chapter.stages) do
      if info.stageId == stageInfo.stageId then
        chapter.stages[index] = clone(stageInfo)
        replaced = true
        break
      end
    end
    if not replaced then
      table.insert(chapter.stages, clone(stageInfo))
    end
  end
  if openStageId then
    chapter.stageOpenProgress = math.max(chapter.stageOpenProgress or 0, openStageId)
  end
end

local function advanceMainlineChapter(profile, scene, stage)
  if scene.sceneType ~= 1 or stage.next ~= nil then
    return false
  end
  local chapter = TableData.GetConfig(stage.chapter_id, "BaseChapter")
  local nextChapterId = chapter and chapter.next
  if not nextChapterId or nextChapterId == 0 then
    return false
  end
  local nextChapter = TableData.GetConfig(nextChapterId, "BaseChapter")
  if not nextChapter or nextChapter.type ~= scene.sceneType
      or nextChapter.pre ~= chapter.id
      or type(nextChapter.stages) ~= "table" or not nextChapter.stages[1] then
    error("章末缺少有效的下一章配置：" .. tostring(nextChapterId))
  end
  scene.currentChapter = nextChapter.id
  scene.currentStage = nextChapter.stages[1]
  scene.curChapterInfo = {
    chapterId = nextChapter.id,
    stages = {},
    stageOpenProgress = nextChapter.stages[1]
  }
  scene.totalPassed = 0
  profile.sceneDirty = true
  profile.chapters = profile.chapters or {}
  profile.chapters[nextChapter.id] = clone(scene.curChapterInfo)
  profile.chapterDirty = true
  if profile.selfDetail and profile.selfDetail.currentStage == 0 then
    profile.selfDetail.currentStage = scene.currentStage
    profile.selfDetailDirty = true
  end
  return true
end

local function addItem(profile, reward)
  profile.itemsDirty = true
  if reward.itemId == ACTOR_EXP_ITEM then
    profile.actor.exp = (profile.actor.exp or 0) + reward.count
    while true do
      local levelConfig = TableData.GetConfig(profile.actor.level or 1, "BasePlayerLevelUp")
      if not levelConfig or not levelConfig.next_exp or levelConfig.next_exp <= 0 or profile.actor.exp < levelConfig.next_exp then
        break
      end
      profile.actor.exp = profile.actor.exp - levelConfig.next_exp
      profile.actor.level = (profile.actor.level or 1) + 1
    end
    return
  end
  profile.items = profile.items or {}
  for _, item in ipairs(profile.items) do
    if item.itemId == reward.itemId then
      item.count = (item.count or 0) + reward.count
      return
    end
  end
  profile.nextItemUid = (profile.nextItemUid or 100000) + 1
  table.insert(profile.items, {
    itemUid = profile.nextItemUid,
    uin = profile.actor.uin,
    itemId = reward.itemId,
    count = reward.count,
    expireStamp = 0
  })
end

local function consumeItem(profile, cost)
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == cost.itemId then
      if (item.count or 0) < cost.count then
        error("材料不足：" .. tostring(cost.itemId))
      end
      item.count = item.count - cost.count
      profile.itemsDirty = true
      return
    end
  end
  error("材料不足：" .. tostring(cost.itemId))
end

function M.new(store)
  local battle = {handlers = {}, prepareResponses = {}}

  local function defaultPrepareInfo(sceneType, stageId, uin, profile)
    local firstUnit = fixture.initData.actorLeft.unitList[1]
    local cardUid = firstUnit.uid
    local leaderCardId = fixture.initData.actorLeft.leaderCardId
    local burstOrderSetting = clone(fixture.initData.actorLeft.burstOrderSetting or {})
    if profile and #(profile.cardList or {}) > 0 and not findCardByUid(profile, cardUid) then
      local firstCard = profile.cardList[1]
      cardUid = tonumber(firstCard.cardUid) or firstCard.cardUid
      leaderCardId = firstCard.cardId
      burstOrderSetting = {{job = cardJob(firstCard.cardId), cardList = {cardUid}}}
    end
    return {
      uin = uin,
      uid = PREPARE_STORE_COMMON,
      sceneType = sceneType,
      stageId = stageId,
      cardUid2Pos = {[cardUid] = firstUnit.pos},
      buildUid2Pos = {},
      specialArray = {},
      leaderCardId = leaderCardId,
      burstOrderSetting = burstOrderSetting
    }
  end

  function battle.initialize_profile()
    local profile = store.load()
    if not profile then
      error("没有可初始化的本地档案")
    end
    profile.cardList = profile.cardList or {}
    if #profile.cardList == 0 then
      for _, unit in ipairs(fixture.initData.actorLeft.unitList) do
        table.insert(profile.cardList, defaultCard(unit, profile.actor.uin))
      end
    end
    for _, card in ipairs(profile.cardList) do
      if not card.fashionId or card.fashionId == 0 then
        card.fashionId = defaultFashionId(card.cardId)
      end
      card.ownFashionIds = card.ownFashionIds or {}
      card.skill2Level = card.skill2Level or {}
      card.gradeUpSkills = card.gradeUpSkills or {}
      card.attributes = card.attributes or {}
    end
    profile.badges = profile.badges or {}
    profile.teams = profile.teams or {}
    profile.chapters = profile.chapters or {}
    profile.prepare = profile.prepare or {}
    local commonPrepare = mapGet(profile.prepare, PREPARE_STORE_COMMON) or mapGet(profile.prepare, 1)
    if not commonPrepare or isStaleFixtureFormation(profile, commonPrepare) then
      commonPrepare = defaultPrepareInfo(1, 50110102, profile.actor.uin, profile)
    end
    commonPrepare.sceneType = commonPrepare.sceneType or 1
    commonPrepare.stageId = commonPrepare.stageId or 50110102
    commonPrepare.uid = commonPrepare.uid or PREPARE_STORE_COMMON
    profile.prepare[PREPARE_STORE_COMMON] = commonPrepare
    profile.nextBattleSeqId = profile.nextBattleSeqId or 1
    profile.processed_battles = profile.processed_battles or {}
    profile.battleResults = profile.battleResults or {}
    profile.battlePrepares = profile.battlePrepares or {}
    profile.passedStages = profile.passedStages or {}
    for stageId, info in pairs(profile.stageInfos or {}) do
      local key = tostring(stageId)
      local id = tonumber(stageId)
      local stage = id and TableData.GetConfig(id, "BaseStage", true)
      local sceneType = (stage and stage.chapter_type) or info.sceneType
      if sceneType == 8 then
        -- Remove general pass entries written by earlier profile initialization.
        profile.passedStages[key] = nil
        if id then profile.passedStages[id] = nil end
      elseif info.hpPercent == 10000 then
        profile.passedStages[key] = true
      end
    end
    local scene = (profile.sceneInfos or {})[1]
    if scene then
      scene.currentChapter = scene.currentChapter or 50000101
      scene.currentStage = scene.currentStage or 50110102
      scene.currentStageOpen = true
      scene.totalPassed = scene.totalPassed or 1
      if scene.currentStage > 50110102 then
        profile.passedStages["50110102"] = true
      end
      if scene.currentStage == 0 then
        local chapter = TableData.GetConfig(scene.currentChapter, "BaseChapter")
        local chapterStages = chapter and chapter.stages or {}
        local finalStageId = chapter and (chapter.chapter_reward_stage or chapterStages[#chapterStages])
        local finalStage = finalStageId and TableData.GetConfig(finalStageId, "BaseStage")
        if finalStage and mapGet(profile.passedStages, finalStageId) then
          advanceMainlineChapter(profile, scene, finalStage)
        end
      end
    end
    store.save(profile)
    return profile
  end

  battle.handlers.PrepareBattleReq = function(msg, head, syncTime)
    if expedition.is_scene(msg.sceneType) then
      return expedition.battle_unavailable()
    end
    local sequence = head and head.sequence
    if sequence and battle.prepareResponses[sequence] then
      return clone(battle.prepareResponses[sequence]), true
    end
    local stage = TableData.GetConfig(msg.stageId, "BaseStage")
    if not stage then
      error("缺少 BaseStage 配置：" .. tostring(msg.stageId))
    end
    requireStageScene(stage, msg.sceneType)
    if msg.sceneType ~= 8 then
      local unavailable = unavailableDrops(stage)
      if unavailable then return unavailable end
    end
    local monsterGroupId = supportedMonsterGroupId(stage)
    if syncTime then syncTime() end
    local profile = store.load()
    local seqId = profile.nextBattleSeqId or 1
    local initData = clone(fixture.initData)
    initData.seqId = seqId
    initData.stageId = msg.stageId
    initData.sceneType = stage.chapter_type
    initData.mapId = stage.map_id
    initData.limitFrame = stage.limit_frame or initData.limitFrame or DEFAULT_LIMIT_FRAME
    initData.quickBattle = false
    if type(initData.randomSeeds) ~= "table" or #initData.randomSeeds == 0 then
      initData.randomSeeds = generateRandomSeeds(seqId)
    end
    if msg.sceneType == 8 then
      assert(battle.frost, "霜冻战斗尚未接入").prepare(profile, initData)
    end
    local actorLeft = initData.actorLeft
    actorLeft.uin = profile.actor.uin
    actorLeft.allSealIds, actorLeft.sealBigAttrs = seals.battle_fields(profile)
    if type(profile.actor.attrItemIds) == "table" and #profile.actor.attrItemIds > 0 then
      actorLeft.attrItemIds = clone(profile.actor.attrItemIds)
    end
    local handBookGrowId = tonumber(profile.actor.activeHandBookGrowId)
    if handBookGrowId and handBookGrowId > 0 then
      actorLeft.handBookGrowId = handBookGrowId
    end
    local formation, entries = resolveFormation(profile, msg)
    local unitList = {}
    for _, entry in ipairs(entries) do
      local card = findCardByUid(profile, entry.uid)
      if not card then
        error("编队卡牌不在本地存档：" .. tostring(entry.uid))
      end
      table.insert(unitList, buildLeftUnit(card, entry.pos, profile, actorLeft))
    end
    actorLeft.unitList = unitList
    actorLeft.leaderCardId = msg.leaderCardId or (formation and formation.leaderCardId) or 0
    actorLeft.burstOrderSetting = clone(msg.burstOrderSetting or (formation and formation.burstOrderSetting) or {})
    if monsterGroupId then
      initData.actorRight = {
        uin = 0,
        monsterGroupId = monsterGroupId,
        unitList = {},
        burstId = 0,
        leaderCardId = 0,
        burstOrderSetting = {},
        allSealIds = {},
        sealBigAttrs = {},
        attrItemIds = {}
      }
    end
    for _, text in ipairs(stage.cost or {}) do
      consumeItem(profile, parseTuple(text))
    end
    local response = {initData = initData, initMd5 = ""}
    profile.nextBattleSeqId = seqId + 1
    profile.battlePrepares = profile.battlePrepares or {}
    profile.battlePrepares[tostring(seqId)] = clone(response)
    store.save(profile)
    if sequence then
      battle.prepareResponses[sequence] = clone(response)
    end
    return response
  end

  battle.handlers.GetStagePrepareInfoReq = function(msg)
    if expedition.is_scene(msg.sceneType) then
      return expedition.battle_unavailable()
    end
    local profile = store.load()
    local info = clone(mapGet(profile.prepare, msg.prepareStoreSceneType or PREPARE_STORE_COMMON)
      or defaultPrepareInfo(msg.sceneType or 1, msg.stageId, profile.actor.uin, profile))
    info.sceneType = msg.sceneType or info.sceneType or 1
    info.stageId = msg.stageId or info.stageId or 50110102
    info.uid = msg.prepareStoreSceneType or info.uid or PREPARE_STORE_COMMON
    return {
      info = info,
      teamState1 = {},
      teamState2 = {},
      extData = "",
      quickBattle = false,
      guildWarCompensateUid = 0,
      guildWarCompensateTime = 0,
      guildWarAssistCardInfos = {}
    }
  end

  battle.handlers.SaveStagePrepareInfoReq = function(msg)
    local profile = store.load()
    profile.prepare = profile.prepare or {}
    local previous = mapGet(profile.prepare, msg.prepareStoreSceneType or PREPARE_STORE_COMMON) or {}
    profile.prepare[msg.prepareStoreSceneType or PREPARE_STORE_COMMON] = {
      uin = profile.actor.uin,
      uid = msg.prepareStoreSceneType or PREPARE_STORE_COMMON,
      sceneType = previous.sceneType or 1,
      stageId = previous.stageId or 50110102,
      cardUid2Pos = clone(msg.cardUid2Pos or {}),
      buildUid2Pos = clone(msg.buildUid2Pos or {}),
      specialArray = {},
      leaderCardId = msg.leaderCardId,
      burstOrderSetting = clone(msg.burstOrderSetting or {})
    }
    store.save(profile)
    return {}
  end

  battle.handlers.GetSceneInfoReq = function(_msg)
    local profile = store.load()
    return {sceneInfos = clone(profile.sceneInfos or {})}
  end

  local function settlePlot(msg, stage)
    if msg.sceneType ~= stage.chapter_type or msg.sceneType ~= 1 then
      error("剧情结算场景尚未实现：" .. tostring(msg.sceneType))
    end
    if msg.win ~= true or msg.abort == true then
      error("剧情关必须完成剧情后才能结算")
    end
    local resultKey = "plot:" .. tostring(msg.sceneType) .. ":" .. tostring(msg.stageId)
    local cached = mapGet(store.load().battleResults, resultKey)
    if cached then
      return clone(cached)
    end
    local applied, result = store.settle_once(resultKey, function(profile)
      for _, text in ipairs(stage.cost or {}) do
        consumeItem(profile, parseTuple(text))
      end
      local scene = findScene(profile, msg.sceneType)
      if not scene then
        error("本地存档缺少主线场景")
      end
      local previousInfo = mapGet(profile.stageInfos, msg.stageId)
      local firstPass = not mapGet(profile.passedStages, msg.stageId)
        and not mainlinePassed(scene, stage)
      local stageInfo = {
        uin = profile.actor.uin,
        stageId = msg.stageId,
        sceneType = msg.sceneType,
        chapterId = stage.chapter_id,
        challengeCount = (previousInfo and previousInfo.challengeCount or 0) + 1,
        challengeStamp = os.time(),
        hpPercent = 10000,
        bottomMissCount = previousInfo and previousInfo.bottomMissCount or 0
      }
      profile.stageInfos = profile.stageInfos or {}
      profile.stageInfos[tostring(msg.stageId)] = stageInfo
      local firstDrops = {}
      if firstPass then
        for _, text in ipairs(stage.first_reward or {}) do
          local reward = parseTuple(text)
          table.insert(firstDrops, reward)
          addItem(profile, reward)
        end
        scene.currentStage = stage.next and stage.next[1] or 0
        scene.totalPassed = (scene.totalPassed or 0) + 1
        profile.passedStages = profile.passedStages or {}
        profile.passedStages[tostring(msg.stageId)] = true
      end
      scene.currentStageOpen = true
      saveChapterStage(scene, stageInfo, scene.currentStage)
      profile.sceneDirty = true
      if scene.curChapterInfo and scene.curChapterInfo.chapterId == stage.chapter_id then
        profile.chapters = profile.chapters or {}
        profile.chapters[stage.chapter_id] = clone(scene.curChapterInfo)
        profile.chapterDirty = true
      end
      if firstPass then
        advanceMainlineChapter(profile, scene, stage)
      end
      local detail = profile.selfDetail or {
        currentStage = scene.currentStage,
        winCount = 0,
        killMobCount = 0
      }
      detail.winCount = (detail.winCount or 0) + 1
      detail.currentStage = scene.currentStage
      profile.selfDetail = detail
      profile.selfDetailDirty = true
      local response = {
        stageId = msg.stageId,
        sceneType = msg.sceneType,
        win = true,
        info = stageInfo,
        currentChapter = scene.currentChapter,
        FirstItemDrops = firstDrops,
        itemDrops = {},
        level = profile.actor.level or 1,
        exp = profile.actor.exp or 0,
        firstPass = firstPass,
        activityDrops = {}
      }
      profile.battleResults = profile.battleResults or {}
      profile.battleResults[resultKey] = clone(response)
      return response
    end)
    if not applied then
      result = mapGet(store.load().battleResults, resultKey)
    end
    if not result then
      error("重复剧情结算缺少首次结果：" .. resultKey)
    end
    local profile = store.load()
    ActorData.UpdateActorInfo(profile.actor)
    ActorData.SaveItemData({items = profile.items or {}, syncKey = 0})
    UIMgr:SendBroadcastMessage(WindowMsgEnum.Common.E_MSG_ITEM_CHANGE)
    return result
  end

  battle.handlers.ChallengeStageReq = function(msg, head, syncTime)
    if expedition.is_scene(msg.sceneType) then
      return expedition.settlement_unavailable()
    end
    if msg.sceneType == 8 then
      if syncTime then syncTime() end
      return assert(battle.frost, "霜冻战斗尚未接入").challenge(msg)
    end
    local stage = TableData.GetConfig(msg.stageId, "BaseStage")
    if stage and stage.type == 3 then
      if syncTime then syncTime() end
      return settlePlot(msg, stage)
    end
    local profile = store.load()
    local cached = msg.seqId and settledBattleResult(profile, msg.seqId)
    if cached then
      return clone(cached), true
    end
    if not msg.seqId or not msg.battleData then
      error("战斗结算缺少 seqId 或 battleData")
    end
    local prepared = mapGet(profile.battlePrepares, msg.seqId)
    if prepared and prepared.initData
        and (prepared.initData.stageId ~= msg.stageId or prepared.initData.sceneType ~= msg.sceneType) then
      error("战斗结算与备战不一致：seqId=" .. tostring(msg.seqId)
        .. " 备战=" .. tostring(prepared.initData.stageId) .. "/" .. tostring(prepared.initData.sceneType)
        .. " 结算=" .. tostring(msg.stageId) .. "/" .. tostring(msg.sceneType))
    end
    if not stage then
      error("缺少 BaseStage 配置：" .. tostring(msg.stageId))
    end
    requireStageScene(stage, msg.sceneType)
    local unavailable = unavailableDrops(stage)
    if unavailable then return unavailable end
    if syncTime then syncTime() end
    local result = nil
    local applied = store.settle_battle(msg.seqId, function(profile)
      local previousInfo = mapGet(profile.stageInfos, msg.stageId)
      local scene = findScene(profile, msg.sceneType)
      local firstPass = not mapGet(profile.passedStages, msg.stageId)
        and not mainlinePassed(scene, stage)
      local challengeCount = previousInfo and (previousInfo.challengeCount or 0) or 0
      local win = msg.win == true and msg.abort ~= true
      local stageInfo = {
        uin = profile.actor.uin,
        stageId = msg.stageId,
        sceneType = msg.sceneType,
        chapterId = stage.chapter_id,
        challengeCount = challengeCount + 1,
        challengeStamp = os.time(),
        hpPercent = win and 10000 or 0,
        bottomMissCount = previousInfo and previousInfo.bottomMissCount or 0
      }
      profile.stageInfos = profile.stageInfos or {}
      profile.stageInfos[tostring(msg.stageId)] = stageInfo
      local firstDrops = {}
      if win and firstPass then
        for _, text in ipairs(stage.first_reward or {}) do
          local reward = parseTuple(text)
          table.insert(firstDrops, reward)
          addItem(profile, reward)
        end
      end
      local createdScene = false
      if not scene then
        scene = {
          sceneType = msg.sceneType or 1,
          currentChapter = stage.chapter_id,
          unlocked = true,
          inOpenTime = true,
          totalPassed = 0,
          rewardedChapter = 0
        }
        createdScene = true
      end
      if win and firstPass then
        scene.currentStage = stage.next and stage.next[1] or 0
        scene.totalPassed = (scene.totalPassed or 0) + 1
        profile.passedStages = profile.passedStages or {}
        profile.passedStages[tostring(msg.stageId)] = true
      end
      scene.currentStageOpen = true
      saveChapterStage(scene, stageInfo, scene.currentStage)
      profile.sceneInfos = profile.sceneInfos or {}
      if createdScene then
        table.insert(profile.sceneInfos, scene)
      end
      profile.sceneDirty = true
      if scene.curChapterInfo and scene.curChapterInfo.chapterId == stage.chapter_id then
        profile.chapters = profile.chapters or {}
        profile.chapters[stage.chapter_id] = clone(scene.curChapterInfo)
        profile.chapterDirty = true
      end
      if win and firstPass then
        advanceMainlineChapter(profile, scene, stage)
      end
      local kills = msg.battleData.killMobCount or 0
      if type(kills) ~= "number" or kills < 0 or kills ~= math.floor(kills) then
        error("战斗击杀数无效")
      end
      local detail = profile.selfDetail or {
        currentStage = scene.currentStage or 50110102,
        winCount = 0,
        killMobCount = 0
      }
      detail.winCount = (detail.winCount or 0) + (win and 1 or 0)
      detail.killMobCount = (detail.killMobCount or 0) + kills
      detail.currentStage = scene.currentStage or detail.currentStage or 50110102
      profile.selfDetail = detail
      profile.selfDetailDirty = true
      result = {
        stageId = msg.stageId,
        sceneType = msg.sceneType,
        win = win,
        info = stageInfo,
        currentChapter = scene.currentChapter,
        FirstItemDrops = firstDrops,
        itemDrops = {},
        battleData = clone(msg.battleData),
        level = profile.actor.level or 1,
        exp = profile.actor.exp or 0,
        firstPass = win and firstPass or false,
        activityDrops = {}
      }
      profile.battleResults = profile.battleResults or {}
      profile.battleResults[tostring(msg.seqId)] = clone(result)
    end)
    if not applied then
      local original = settledBattleResult(store.load(), msg.seqId)
      if not original then
        error("重复结算缺少首次结果：" .. tostring(msg.seqId))
      end
      return clone(original), true
    end
    local profile = store.load()
    ActorData.UpdateActorInfo(profile.actor)
    ActorData.SaveItemData({items = profile.items or {}, syncKey = 0})
    UIMgr:SendBroadcastMessage(WindowMsgEnum.Common.E_MSG_ITEM_CHANGE)
    return result
  end

  battle.handlers.FinishPlotReq = function(msg, head)
    if type(msg) ~= "table" then
      error("剧情完成请求无效")
    end
    local plotId = msg.plotId
    if plotId ~= nil and (type(plotId) ~= "number" or plotId <= 0 or plotId % 1 ~= 0) then
      error("剧情 ID 无效：" .. tostring(plotId))
    end
    if msg.skip ~= nil and type(msg.skip) ~= "boolean" then
      error("剧情 skip 必须是布尔值")
    end
    local stepIds = msg.stepIds or {}
    if type(stepIds) ~= "table" then
      error("剧情奖励步骤必须是数组")
    end
    for _, stepId in ipairs(stepIds) do
      if type(stepId) ~= "number" or stepId <= 0 or stepId % 1 ~= 0 then
        error("剧情奖励步骤无效：" .. tostring(stepId))
      end
    end
    if plotId == nil and #stepIds == 0 then
      error("剧情完成请求缺少 plotId 或 stepIds")
    end
    if type(head) ~= "table" or type(head.sequence) ~= "number" then
      error("剧情完成请求缺少 sequence")
    end
    local session = store.load().transactionSession or 1
    local transactionKey = "plot-finish:" .. tostring(session) .. ":" .. tostring(head.sequence)
      .. ":" .. tostring(plotId or 0) .. ":" .. table.concat(stepIds, ",")
    local _, response = store.settle_once(transactionKey, function(profile)
      local finished = false
      if plotId then
        local plotIdLst = profile.plotIdLst or {}
        for _, finishedId in ipairs(plotIdLst) do
          if finishedId == plotId then
            finished = true
            break
          end
        end
        if not finished then
          table.insert(plotIdLst, plotId)
          profile.plotIdLst = plotIdLst
          profile.plotsDirty = true
        end
      end
      local rewards = {}
      if not finished then
        profile.plotRewardSteps = profile.plotRewardSteps or {}
        for _, stepId in ipairs(stepIds) do
          local stepKey = tostring(stepId)
          if not profile.plotRewardSteps[stepKey] then
            local config = TableData.GetConfig(stepId, "BasePlotReward")
            if not config then
              error("缺少 BasePlotReward 配置：" .. tostring(stepId))
            end
            for _, text in ipairs(config.reward or {}) do
              local reward = parseTuple(text)
              table.insert(rewards, reward)
              addItem(profile, reward)
            end
            profile.plotRewardSteps[stepKey] = true
          end
        end
      end
      return {
        plotId = plotId,
        stepIds = clone(stepIds),
        skip = msg.skip == true,
        rewards = rewards
      }
    end)
    if response and #(response.rewards or {}) > 0 then
      local profile = store.load()
      ActorData.UpdateActorInfo(profile.actor)
      ActorData.SaveItemData({items = profile.items or {}, syncKey = 0})
      UIMgr:SendBroadcastMessage(WindowMsgEnum.Common.E_MSG_ITEM_CHANGE)
    end
    return response
  end

  return battle
end

return M
