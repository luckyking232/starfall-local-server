local M = {}

local SCENE_TYPE = 6
local FIRST_STAGE = 50110102
local CHAPTER_ID = 50000101
local BUFF_ID = 46201101
local WAVE_MAPS = {101, 102}
local PREPARE_STORE_COMMON = 10000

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

local function firstKey(map)
  local key = next(map)
  return key
end

function M.new(store, battle)
  if type(store) ~= "table" or type(store.load) ~= "function"
      or type(store.save) ~= "function" or type(store.settle_once) ~= "function" then
    error("OfflineExpedition 需要带事务的存档 store")
  end
  if type(battle) ~= "table" or type(battle.handlers) ~= "table"
      or type(battle.handlers.PrepareBattleReq) ~= "function" then
    error("OfflineExpedition 需要原战斗备战处理器")
  end
  local expedition = {
    handlers = {},
    localSimulation = true,
    reconstructed = true,
    prepareResponses = {},
  }

  local function stageConfig(stageId)
    local config = TableData.GetConfig(stageId, "BaseStage")
    if not config then
      error("本地重建远征缺少 BaseStage：" .. tostring(stageId))
    end
    if config.type ~= 1 then
      error("本地重建远征只支持真实普通战斗关卡：" .. tostring(stageId))
    end
    config.expedition_map_list = clone(WAVE_MAPS)
    return config
  end

  local function nextBattleStage(stageId, visited)
    visited = visited or {}
    if visited[stageId] then
      error("本地重建远征关卡链存在循环")
    end
    visited[stageId] = true
    local config = TableData.GetConfig(stageId, "BaseStage")
    if not config then
      error("本地重建远征缺少后续关卡：" .. tostring(stageId))
    end
    for _, nextId in ipairs(config.next or {}) do
      local nextConfig = TableData.GetConfig(nextId, "BaseStage")
      if nextConfig and nextConfig.type == 1 and nextConfig.monster_group_list
          and nextConfig.monster_group_list[1] then
        return nextId
      end
      if nextConfig then
        return nextBattleStage(nextId, visited)
      end
    end
    return nil
  end

  local function monsterGroupId(config, waveIndex)
    if waveIndex == 1 then
      return assert(config.monster_group_list and config.monster_group_list[1],
        "本地重建远征缺少怪物组：" .. tostring(config.id))
    end
    local nextId = nextBattleStage(config.id)
    if nextId then
      local nextConfig = stageConfig(nextId)
      return nextConfig.monster_group_list[1]
    end
    return config.monster_group_list[1]
  end

  local SOURCE_CHAPTER_IDS = {CHAPTER_ID, 50000102, 50000103, 50000104}
  local CHAPTER_IDS = {50900101, 50900102, 50900103, 50900104}
  local STAGE_CHAPTER = {}
  local EXPEDITION_STAGES = {}
  local chaptersConfigured = false

  local function configureChapters()
    if chaptersConfigured then
      return
    end
    local chapterTable = TableData.GetTable("BaseChapter")
    for index, sourceId in ipairs(SOURCE_CHAPTER_IDS) do
      local source = assert(TableData.GetConfig(sourceId, "BaseChapter"), "本地重建远征缺少来源章节")
      local chapterId = CHAPTER_IDS[index]
      local existing = TableData.GetConfig(chapterId, "BaseChapter", true)
      assert(existing == nil or existing.localSimulation == true
        and existing.reconstructedFrom == sourceId, "本地重建远征章节 ID 冲突")
      local stages = {}
      for _, stageId in ipairs(source.stages) do
        local config = TableData.GetConfig(stageId, "BaseStage")
        if config and config.type == 1 and config.monster_group_list and config.monster_group_list[1] then
          table.insert(stages, stageId)
          if #stages == 3 then
            break
          end
        end
      end
      assert(#stages == 3, "本地重建远征每章需要三场真实战斗：" .. tostring(sourceId))
      local config = clone(source)
      config.id = chapterId
      config.pre = index > 1 and CHAPTER_IDS[index - 1] or 0
      config.next = CHAPTER_IDS[index + 1]
      config.stages = stages
      config.chapter_reward = {}
      config.chapter_reward_stage = 0
      config.localSimulation = true
      config.reconstructedFrom = sourceId
      chapterTable[chapterId] = config
      for _, stageId in ipairs(stages) do
        assert(STAGE_CHAPTER[stageId] == nil, "本地重建远征关卡重复")
        STAGE_CHAPTER[stageId] = chapterId
        table.insert(EXPEDITION_STAGES, stageId)
      end
    end
    assert(TableData.GetConfig(BUFF_ID, "BaseSkillBuffPre"), "本地重建远征缺少增益配置")
    chaptersConfigured = true
  end

  local function defaultChapters()
    configureChapters()
    local chapters = {}
    for _, chapterId in ipairs(CHAPTER_IDS) do
      table.insert(chapters, {chapterId = chapterId, unlockStamp = 0, buffID = BUFF_ID})
    end
    return chapters
  end

  local function nextExpeditionStage(stageId)
    for index, id in ipairs(EXPEDITION_STAGES) do
      if id == stageId then
        return EXPEDITION_STAGES[index + 1]
      end
    end
    return nil
  end

  function expedition.initialize_profile()
    local profile = store.load()
    if not profile then
      error("没有可初始化的本地重建远征存档")
    end
    local chapters = defaultChapters()
    if not profile.expedition then
      profile.expedition = {
        localSimulation = true,
        curStage = FIRST_STAGE,
        records = {},
        rewards = {},
        cycle = 1,
        highPassStar = 0,
        nextRefreshStamp = os.time() + 30 * 86400,
        chapters = chapters,
      }
    end
    local state = profile.expedition
    if state.localSimulation ~= true then
      error("本地重建远征存档缺少 localSimulation 标记")
    end
    local oldChapters = state.chapters or {}
    state.chapters = {}
    for index, chapter in ipairs(chapters) do
      local old = oldChapters[index]
      if old and old.chapterId == chapter.chapterId then
        chapter.unlockStamp = old.unlockStamp or 0
        chapter.buffID = old.buffID or BUFF_ID
      end
      state.chapters[index] = chapter
    end
    state.records = state.records or {}
    state.rewards = state.rewards or {}
    state.cycle = state.cycle or 1
    state.highPassStar = state.highPassStar or 0
    state.nextRefreshStamp = state.nextRefreshStamp or os.time() + 30 * 86400
    profile.expeditionPrepare = profile.expeditionPrepare or {}
    profile.expeditionRuns = profile.expeditionRuns or {}
    profile.expeditionResults = profile.expeditionResults or {}
    store.save(profile)
    return state
  end

  local function state(profile)
    local current = profile.expedition
    if not current or current.localSimulation ~= true then
      error("本地重建远征存档缺少 localSimulation 标记")
    end
    return current
  end

  local function defaultFormations(profile)
    local result = {}
    local used = {}
    for _, card in ipairs(profile.cardList or {}) do
      if #result >= 2 then
        break
      end
      if not used[card.cardUid] then
        used[card.cardUid] = true
        local index = #result + 1
        local config = TableData.GetConfig(card.cardId, "BaseCard")
        table.insert(result, {
          index = index,
          cardUid2Pos = {[card.cardUid] = index == 1 and 101 or 102},
          leaderCardId = card.cardId,
          burstOrderSetting = {{job = config and config.type or 0, cardList = {card.cardUid}}},
        })
      end
    end
    if #result < 2 then
      error("本地重建远征至少需要两张不同角色")
    end
    return result
  end

  local function upvalueIndex(fn, name)
    for index = 1, 100 do
      local key = debug.getupvalue(fn, index)
      if not key then
        return nil
      end
      if key == name then
        return index
      end
    end
    return nil
  end

  local function installFormationFilter(window)
    if type(window) ~= "table" or window._offlineExpeditionFilter then
      return
    end
    local sceneIndex = assert(upvalueIndex(window.GetEmbattledCardMaxCount, "sceneType"), "FormationWindow 缺少 sceneType")
    local teamIndex = assert(upvalueIndex(window.ChangeTeamIndex, "curTeamIndex"), "FormationWindow 缺少 curTeamIndex")
    local paramIndex = assert(upvalueIndex(window.ClickBattle, "formationParam"), "FormationWindow 缺少 formationParam")
    local original = window.GetCardEnableList
    window.GetCardEnableList = function(...)
      local scene = select(2, debug.getupvalue(window.GetEmbattledCardMaxCount, sceneIndex))
      local params = select(2, debug.getupvalue(window.ClickBattle, paramIndex))
      if scene == SCENE_TYPE and params and STAGE_CHAPTER[params.stageId] then
        local wave = select(2, debug.getupvalue(window.ChangeTeamIndex, teamIndex))
        local available = {}
        for _, card in ipairs(original(...)) do
          local selected, _, index = window.IsCardSelect(card)
          if not (selected and index and index ~= wave) then
            table.insert(available, card)
          end
        end
        return available
      end
      return original(...)
    end
    window._offlineExpeditionFilter = true
  end

  local function installFormationAdapter()
    if not FormationMgr or type(FormationMgr.TryOpenFormationWindow) ~= "function"
        or expedition.formationAdapter then
      return
    end
    expedition.formationAdapter = FormationMgr.TryOpenFormationWindow
    FormationMgr.TryOpenFormationWindow = function(params, ...)
      if params and params.sceneType == SCENE_TYPE and STAGE_CHAPTER[params.stageId] then
        local stageTable = TableData.GetTable("BaseStage")
        local original = assert(stageTable[params.stageId], "本地重建远征缺少原关卡配置")
        local copy = clone(original)
        copy.chapter_type = SCENE_TYPE
        stageTable[params.stageId] = copy
        local result = table.pack(pcall(expedition.formationAdapter, params, ...))
        stageTable[params.stageId] = original
        if not result[1] then
          error(result[2])
        end
        return table.unpack(result, 2, result.n)
      end
      return expedition.formationAdapter(params, ...)
    end
    local originalRequire = require
    require = function(name)
      local module = originalRequire(name)
      if name == "FormationWindow" then
        installFormationFilter(module)
      end
      return module
    end
  end

  function expedition.get_prepare(msg)
    installFormationAdapter()
    if not STAGE_CHAPTER[msg.stageId] then
      error("关卡不属于本地重建远征：" .. tostring(msg.stageId))
    end
    local profile = store.load()
    local stage = stageConfig(msg.stageId)
    local formations = mapGet(profile.expeditionPrepare, stage.id)
    if not formations then
      formations = defaultFormations(profile)
      profile.expeditionPrepare[stage.id] = clone(formations)
      store.save(profile)
    end
    return {
      info = {
        uin = profile.actor.uin,
        uid = PREPARE_STORE_COMMON,
        sceneType = SCENE_TYPE,
        stageId = stage.id,
        cardUid2Pos = {},
        buildUid2Pos = {},
        specialArray = clone(formations),
        leaderCardId = formations[1].leaderCardId,
        burstOrderSetting = clone(formations[1].burstOrderSetting or {}),
      },
      teamState1 = {},
      teamState2 = {},
      extData = "",
      quickBattle = false,
      guildWarCompensateUid = 0,
      guildWarCompensateTime = 0,
      guildWarAssistCardInfos = {},
    }
  end

  local function validateFormations(formations, stageId)
    if type(formations) ~= "table" or #formations ~= 2 then
      error("本地重建远征需要 specialArray 的两波编队")
    end
    local used = {}
    for index = 1, 2 do
      local formation = formations[index]
      if type(formation) ~= "table" or formation.index ~= index
          or type(formation.cardUid2Pos) ~= "table" or next(formation.cardUid2Pos) == nil then
        error("本地重建远征第 " .. tostring(index) .. " 波编队无效")
      end
      local mapConfig = TableData.GetConfig(WAVE_MAPS[index], "BaseExpeditionMap")
      local count = 0
      for uid, pos in pairs(formation.cardUid2Pos) do
        if type(pos) ~= "number" then
          error("本地重建远征站位无效：" .. tostring(uid))
        end
        if used[uid] then
          error("同一角色不能重复出战：" .. tostring(uid))
        end
        used[uid] = true
        count = count + 1
      end
      if count > mapConfig.role_num then
        error("本地重建远征第 " .. tostring(index) .. " 波超出人数上限")
      end
    end
    if not STAGE_CHAPTER[stageId] then
      error("关卡不属于本地重建远征：" .. tostring(stageId))
    end
    stageConfig(stageId)
  end

  local function buildWave(profile, run, waveIndex)
    run.waves = run.waves or {}
    if run.waves[waveIndex] then
      return clone(run.waves[waveIndex])
    end
    local formation = run.specialArray[waveIndex]
    local response = battle.handlers.PrepareBattleReq({
      sceneType = 1,
      stageId = run.stageId,
      cardUid2Pos = formation.cardUid2Pos,
      leaderCardId = formation.leaderCardId,
      burstOrderSetting = formation.burstOrderSetting,
    }, nil)
    local initData = response.initData
    run.seqId = run.seqId or initData.seqId
    initData.seqId = run.seqId
    initData.sceneType = SCENE_TYPE
    initData.specialBattleIndex = waveIndex
    initData.mapId = TableData.GetConfig(WAVE_MAPS[waveIndex], "BaseExpeditionMap").map_id
    initData.actorRight.monsterGroupId = monsterGroupId(stageConfig(run.stageId), waveIndex)
    initData.quickBattle = false
    if not formation.burstOrderSetting then
      local uid = firstKey(formation.cardUid2Pos)
      local config = TableData.GetConfig(formation.leaderCardId, "BaseCard")
      initData.actorLeft.burstOrderSetting = {{job = config and config.type or 0, cardList = {uid}}}
    end
    local result = {initData = initData, initMd5 = ""}
    run.waves[waveIndex] = clone(result)
    local latest = store.load()
    latest.expeditionRuns[tostring(run.seqId)] = clone(run)
    latest.battlePrepares[tostring(run.seqId)] = clone(result)
    store.save(latest)
    return result
  end

  function expedition.prepare(msg, head)
    if type(msg) ~= "table" then
      error("本地重建远征备战请求无效")
    end
    if head and expedition.prepareResponses[head.sequence] then
      return clone(expedition.prepareResponses[head.sequence])
    end
    validateFormations(msg.specialArray, msg.stageId)
    local profile = store.load()
    local run = {
      stageId = msg.stageId,
      specialArray = clone(msg.specialArray),
      waves = {},
    }
    local first = buildWave(profile, run, 1)
    run.seqId = first.initData.seqId
    local latest = store.load()
    latest.expeditionRuns[tostring(run.seqId)] = clone(run)
    latest.expeditionPrepare[msg.stageId] = clone(msg.specialArray)
    store.save(latest)
    if head then
      expedition.prepareResponses[head.sequence] = clone(first)
    end
    return first
  end

  local function achievedChallenges(config, battleData)
    local achieved = {}
    local targetInfo = battleData.challengeTargetInfo
    for _, condition in ipairs(config.challenge_condition or {}) do
      if type(targetInfo) == "table" and targetInfo[condition] == true then
        table.insert(achieved, condition)
      end
    end
    return achieved
  end

  local function countStars(records)
    local total = 0
    for _, record in ipairs(records or {}) do
      total = total + #(record.challenged or {})
    end
    return total
  end

  expedition.handlers.GetExpeditionInfoReq = function(_msg)
    local profile = store.load()
    local current = state(profile)
    if ExpeditionMgr and type(ExpeditionMgr.IsClearedThisTime) == "function"
        and not expedition.completionHook then
      expedition.completionHook = ExpeditionMgr.IsClearedThisTime
      ExpeditionMgr.IsClearedThisTime = function()
        local saved = store.load().expedition
        if saved and saved.localSimulation == true then
          return #(saved.records or {}) >= #EXPEDITION_STAGES
        end
        return expedition.completionHook()
      end
    end
    if not expedition.noticeShown and FloatTipsUtil and FloatTipsUtil.ShowWarnTips then
      FloatTipsUtil.ShowWarnTips("本地重建远征：使用原客户端资源，非线上原始关卡")
      expedition.noticeShown = true
    end
    return {
      curStage = current.curStage,
      chapters = clone(current.chapters),
      nextRefreshStamp = current.nextRefreshStamp,
      records = clone(current.records),
      rewards = clone(current.rewards),
      highPassStar = countStars(current.records),
      cycle = current.cycle,
    }
  end

  function expedition.challenge(msg, _head)
    if type(msg) ~= "table" or type(msg.seqId) ~= "number" then
      error("本地重建远征结算缺少 seqId")
    end
    if type(msg.battleData) ~= "table" or type(msg.battleData.initData) ~= "table" then
      error("本地重建远征结算缺少 battleData")
    end
    local waveIndex = msg.battleData.initData.specialBattleIndex
    if waveIndex ~= 1 and waveIndex ~= 2 then
      error("本地重建远征波次无效：" .. tostring(waveIndex))
    end
    local resultKey = "expedition:" .. tostring(msg.seqId) .. ":" .. tostring(waveIndex)
    local cached = mapGet(store.load().expeditionResults, resultKey)
    if cached then
      return clone(cached)
    end
    local profile = store.load()
    local run = mapGet(profile.expeditionRuns, msg.seqId)
    if not run or run.stageId ~= msg.stageId or msg.sceneType ~= SCENE_TYPE then
      error("本地重建远征结算与备战不一致")
    end
    local prepared = mapGet(profile.battlePrepares, msg.seqId)
    if not prepared or prepared.initData.specialBattleIndex ~= waveIndex
        or prepared.initData.stageId ~= msg.stageId or prepared.initData.sceneType ~= SCENE_TYPE then
      error("本地重建远征结算缺少对应波次备战")
    end
    local win = msg.win == true and msg.abort ~= true
    local nextWave
    if win and waveIndex == 1 then
      nextWave = buildWave(profile, run, 2)
      nextWave.initData.seqId = msg.seqId
    end
    local _, response = store.settle_once(resultKey, function(current)
      local result = {
        stageId = msg.stageId,
        sceneType = SCENE_TYPE,
        win = win,
        FirstItemDrops = {},
        itemDrops = {},
        battleData = clone(msg.battleData),
        level = current.actor.level or 1,
        exp = current.actor.exp or 0,
        firstPass = false,
        activityDrops = {},
      }
      if win and waveIndex == 1 then
        result.nextInitData = clone(nextWave.initData)
      elseif win then
        local config = stageConfig(run.stageId)
        local record = {
          stageId = run.stageId,
          challenged = achievedChallenges(config, msg.battleData),
          battleUid = {msg.seqId},
        }
        local records = state(current).records
        local replaced = false
        for index, old in ipairs(records) do
          if old.stageId == run.stageId then
            records[index] = record
            replaced = true
            break
          end
        end
        if not replaced then
          table.insert(records, record)
        end
        state(current).records = records
        state(current).highPassStar = countStars(records)
        state(current).curStage = nextExpeditionStage(run.stageId) or -1
        result.firstPass = true
        result.currentChapter = STAGE_CHAPTER[run.stageId]
        result.info = {
          uin = current.actor.uin,
          stageId = run.stageId,
          sceneType = SCENE_TYPE,
          chapterId = STAGE_CHAPTER[run.stageId],
          challengeCount = 1,
          challengeStamp = os.time(),
          hpPercent = 10000,
          bottomMissCount = 0,
        }
      end
      current.expeditionResults[resultKey] = clone(result)
      return result
    end)
    if not response then
      error("本地重建远征结算缺少首次结果：" .. resultKey)
    end
    local current = store.load()
    ActorData.UpdateActorInfo(current.actor)
    ActorData.SaveItemData({items = current.items or {}, syncKey = 0})
    UIMgr:SendBroadcastMessage(WindowMsgEnum.Common.E_MSG_ITEM_CHANGE)
    return response
  end

  return expedition
end

return M
