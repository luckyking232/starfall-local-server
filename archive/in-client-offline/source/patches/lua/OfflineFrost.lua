local M = {}

local FIRST_STAGE = 50190001
local TUPLE_TYPE_ITEM = 1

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
  if type(map) ~= "table" then
    return nil
  end
  local value = map[key]
  if value ~= nil then
    return value
  end
  return map[tostring(key)]
end

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tostring(tableName) .. " 配置：" .. tostring(id))
  end
  return config
end

local function requireInteger(value, label)
  if type(value) ~= "number" or value % 1 ~= 0 or value < 0 then
    error(label .. " 必须是非负整数：" .. tostring(value))
  end
  return value
end

local function requireSequence(head)
  local sequence = type(head) == "table" and head.sequence or nil
  if sequence == nil or tostring(sequence) == "" then
    error("霜冻领奖请求缺少 sequence")
  end
  return tostring(sequence)
end

local function requireSession(store, session)
  if session == nil then
    local profile = store.load()
    session = type(profile) == "table" and profile.transactionSession or 1
  end
  if type(session) ~= "number" or session % 1 ~= 0 or session < 1 then
    error("霜冻会话 session 无效")
  end
  return session
end

local function chapterForType()
  for _, config in pairs(TableData.GetTable("BaseChapter")) do
    if config.type == 8 and config.stages and config.stages[1] == FIRST_STAGE then
      return config
    end
  end
  error("缺少霜冻章节配置")
end

local function getStage(current, stageId)
  for _, stage in ipairs(current.stages or {}) do
    if stage.stageId == stageId then
      return stage
    end
  end
  return nil
end

local function firstTargetCompleted(stage)
  local config = requireConfig(stage.stageId, "BaseStage")
  local first = config.challenge_condition and config.challenge_condition[1]
  return first ~= nil and (mapGet(stage.targets, first) or 0) >= 1
end

local function buffGrade(current, buffId)
  local result = 0
  for _, stage in ipairs(current.stages) do
    local config = requireConfig(stage.stageId, "BaseStage")
    if config.buff_add == buffId then
      result = math.max(result, stage.buffLayer)
    end
  end
  return result
end

local function refresh(current)
  local chapter = requireConfig(current.chapterId, "BaseChapter")
  current.stages = current.stages or {}
  current.openStages = {}
  current.highScore = current.highScore or {}
  current.buffList = {}
  for index, stageId in ipairs(chapter.stages) do
    local config = requireConfig(stageId, "BaseStage")
    local stage = getStage(current, stageId)
    if not stage then
      stage = {stageId = stageId, buffLayer = 0, targets = {}, openStamp = 0, score = 0}
      table.insert(current.stages, stage)
    end
    stage.buffLayer = requireInteger(stage.buffLayer or 0, "霜冻增益层数")
    stage.score = requireInteger(stage.score or 0, "霜冻积分")
    stage.openStamp = stage.openStamp or 0
    stage.targets = stage.targets or {}
    for _, targetId in ipairs(config.challenge_condition or {}) do
      requireConfig(targetId, "BaseStageChallenge")
      local state = mapGet(stage.targets, targetId) or 0
      if type(state) ~= "number" or state % 1 ~= 0 or state < 0 or state > 2 then
        error("霜冻目标状态无效：" .. tostring(targetId))
      end
      stage.targets[targetId] = state
    end
    local progressed = stage.score > 0 or stage.buffLayer > 0
    for _, state in pairs(stage.targets) do
      progressed = progressed or state > 0
    end
    local unlocked = index == 1 or progressed
    if index > 1 and (config.pre or (config.unlock_buff and #config.unlock_buff > 0)) then
      local requirementsMet = true
      if config.pre then
        local previous = getStage(current, config.pre)
        requirementsMet = previous ~= nil and firstTargetCompleted(previous)
      end
      for _, text in ipairs(config.unlock_buff or {}) do
        local buffId, count = tostring(text):match("^(%d+):(%d+)$")
        if not buffId then
          error("霜冻解锁增益格式无效：" .. tostring(text))
        end
        requirementsMet = requirementsMet and buffGrade(current, tonumber(buffId)) >= tonumber(count)
      end
      unlocked = unlocked or requirementsMet
    end
    stage.isUnLock = unlocked
    if unlocked then
      table.insert(current.openStages, stageId)
    end
    if (mapGet(current.highScore, stageId) or 0) > 0 then
      current.highScore[stageId] = mapGet(current.highScore, stageId)
    end
  end
  for _, stageId in ipairs(chapter.stages) do
    local buffId = requireConfig(stageId, "BaseStage").buff_add
    if buffId then
      current.buffList[buffId] = buffGrade(current, buffId)
    end
  end
  if current.chapterTarget ~= 2 then
    local challenge = requireConfig(chapter.challenge_condition, "BaseStageChallenge")
    local condition = challenge.condition and challenge.condition[1]
    local threshold = tostring(condition):match("^12:(%d+)$")
    if not threshold then
      error("不支持的霜冻章节目标：" .. tostring(condition))
    end
    local complete = true
    for _, stageId in ipairs(chapter.stages) do
      complete = complete and (mapGet(current.highScore, stageId) or 0) >= tonumber(threshold)
    end
    current.chapterTarget = complete and 1 or 0
  end
  return current
end

local function state(profile)
  local exploration = profile.manorExploration
  if not exploration or exploration.localSimulation ~= true or exploration.reconstructed ~= true then
    error("霜冻存档缺少本地重建标记")
  end
  local current = exploration.frostInfo
  if not current then
    local chapter = chapterForType()
    current = {
      localSimulation = true,
      chapterId = chapter.id,
      endStamp = os.time() + 30 * 86400,
      stages = {},
      chapterTarget = 0,
      buffList = {},
      openStages = {},
      highScore = {},
    }
    exploration.frostInfo = current
  end
  if current.localSimulation ~= true then
    error("霜冻存档缺少 localSimulation 标记")
  end
  current.chapterId = current.chapterId or chapterForType().id
  if not current.endStamp or current.endStamp <= os.time() then
    current.endStamp = os.time() + 30 * 86400
  end
  return refresh(current)
end

local function getInfo(profile)
  local current = state(profile)
  return {
    chapterId = current.chapterId,
    endStamp = current.endStamp,
    stages = clone(current.stages),
    chapterTarget = current.chapterTarget,
    buffList = clone(current.buffList),
    openStages = clone(current.openStages),
    highScore = clone(current.highScore),
  }
end

local function allocateItemUid(profile)
  local nextUid = math.tointeger(profile.nextItemUid or 100000)
  if not nextUid then
    error("存档 nextItemUid 无效")
  end
  local used = {}
  for _, item in ipairs(profile.items or {}) do
    used[tostring(item.itemUid)] = true
  end
  repeat
    nextUid = nextUid + 1
  until not used[tostring(nextUid)]
  profile.nextItemUid = nextUid
  return nextUid
end

local function grantItem(profile, itemId, count)
  local existing
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then
      existing = item
      item.count = (item.count or 0) + count
      break
    end
  end
  if not existing then
    profile.items = profile.items or {}
    existing = {
      itemUid = allocateItemUid(profile),
      uin = profile.actor.uin,
      itemId = itemId,
      count = count,
      expireStamp = 0,
    }
    table.insert(profile.items, existing)
  end
  return existing
end

function M.new(store, session)
  if type(store) ~= "table" or type(store.load) ~= "function"
      or type(store.save) ~= "function" or type(store.settle_once) ~= "function"
      or type(store.settle_battle) ~= "function" then
    error("OfflineFrost 需要带事务的存档 store")
  end
  local sessionKey = requireSession(store, session)
  local frost = {handlers = {}, localSimulation = true}

  function frost.initialize_profile()
    local profile = store.load()
    if not profile or not profile.actor then
      error("没有可初始化的霜冻存档")
    end
    state(profile)
    store.save(profile)
  end

  function frost.get_info()
    return getInfo(store.load())
  end

  frost.handlers.BuffStageGetInfoReq = function(_msg)
    return frost.get_info()
  end

  function frost.prepare(profile, initData)
    local stageId = initData and initData.stageId
    local config = requireConfig(stageId, "BaseStage")
    if config.chapter_type ~= 8 then
      error("不是霜冻关卡：" .. tostring(stageId))
    end
    local current = state(profile)
    local stage = getStage(current, stageId)
    if not stage or not stage.isUnLock then
      error("霜冻关卡尚未解锁：" .. tostring(stageId))
    end
    local layers = stage.buffLayer
    if config.inherit_stage_id then
      local inherited = getStage(current, config.inherit_stage_id)
      if not inherited then
        error("霜冻继承关卡缺少记录：" .. tostring(config.inherit_stage_id))
      end
      layers = layers + inherited.buffLayer
    end
    if config.buff_add then
      initData.buffs = {{key = config.buff_add, value = layers}}
    else
      initData.buffs = {}
      for buffId, count in pairs(current.buffList) do
        table.insert(initData.buffs, {key = buffId, value = count})
      end
      table.sort(initData.buffs, function(a, b) return a.key < b.key end)
    end
    return initData
  end

  function frost.challenge(msg)
    if type(msg) ~= "table" or not msg.seqId or type(msg.battleData) ~= "table" then
      error("霜冻结算缺少 seqId 或 battleData")
    end
    local cached = mapGet(store.load().battleResults, msg.seqId)
    if cached then
      return clone(cached)
    end
    local result
    local applied = store.settle_battle(msg.seqId, function(profile)
      local stageConfig = requireConfig(msg.stageId, "BaseStage")
      if msg.sceneType ~= 8 or stageConfig.chapter_type ~= 8 then
        error("霜冻结算场景不匹配：" .. tostring(msg.sceneType))
      end
      local prepared = mapGet(profile.battlePrepares, msg.seqId)
      if not prepared or not prepared.initData then
        error("霜冻结算缺少备战：" .. tostring(msg.seqId))
      end
      if prepared.initData.stageId ~= msg.stageId or prepared.initData.sceneType ~= 8 then
        error("霜冻结算与备战不一致：" .. tostring(msg.seqId))
      end
      local resultData = msg.battleData.challengeResultData
      if type(resultData) ~= "table" then
        error("霜冻结算缺少 challengeResultData")
      end
      local score = requireInteger(resultData.score, "霜冻积分")
      local layers = requireInteger(mapGet(resultData.buffList, stageConfig.buff_add) or 0, "霜冻增益层数")
      local kills = requireInteger(msg.battleData.killMobCount or 0, "战斗击杀数")
      local win = msg.win == true and msg.abort ~= true
      local current = state(profile)
      local stage = getStage(current, msg.stageId)
      if not stage or not stage.isUnLock then
        error("霜冻结算关卡尚未解锁：" .. tostring(msg.stageId))
      end
      local previousInfo = mapGet(profile.stageInfos, msg.stageId)
      local stageInfo = {
        uin = profile.actor.uin,
        stageId = msg.stageId,
        sceneType = 8,
        chapterId = stageConfig.chapter_id,
        challengeCount = (previousInfo and previousInfo.challengeCount or 0) + 1,
        challengeStamp = os.time(),
        hpPercent = win and 10000 or 0,
        bottomMissCount = previousInfo and previousInfo.bottomMissCount or 0,
      }
      profile.stageInfos = profile.stageInfos or {}
      profile.stageInfos[tostring(msg.stageId)] = stageInfo
      if win then
        stage.score = score
        current.highScore[msg.stageId] = math.max(mapGet(current.highScore, msg.stageId) or 0, score)
        stage.buffLayer = math.max(stage.buffLayer, layers)
        for _, targetId in ipairs(stageConfig.challenge_condition or {}) do
          local challengeConfig = requireConfig(targetId, "BaseStageChallenge")
          local threshold = challengeConfig.condition and challengeConfig.condition[1]
            and challengeConfig.condition[1]:match("^11:(%d+)$")
          if not threshold then
            error("不支持的霜冻目标条件：" .. tostring(targetId))
          end
          if score >= tonumber(threshold) and mapGet(stage.targets, targetId) == 0 then
            stage.targets[targetId] = 1
          end
        end
      end
      refresh(current)
      local detail = profile.selfDetail or {winCount = 0, killMobCount = 0}
      detail.winCount = (detail.winCount or 0) + (win and 1 or 0)
      detail.killMobCount = (detail.killMobCount or 0) + kills
      profile.selfDetail = detail
      profile.selfDetailDirty = true
      result = {
        stageId = msg.stageId,
        sceneType = 8,
        win = win,
        info = stageInfo,
        currentChapter = stageConfig.chapter_id,
        FirstItemDrops = {},
        itemDrops = {},
        battleData = clone(msg.battleData),
        level = profile.actor.level or 1,
        exp = profile.actor.exp or 0,
        firstPass = false,
        activityDrops = {},
      }
      profile.battleResults = profile.battleResults or {}
      profile.battleResults[tostring(msg.seqId)] = clone(result)
    end)
    if not applied then
      local original = mapGet(store.load().battleResults, msg.seqId)
      if not original then
        error("重复霜冻结算缺少首次结果：" .. tostring(msg.seqId))
      end
      return clone(original)
    end
    return result
  end

  frost.handlers.BuffStageRewardReq = function(msg, head)
    if type(msg) ~= "table" or type(msg.rewardStage) ~= "number" or type(msg.rewardId) ~= "number" then
      error("霜冻领奖请求无效")
    end
    local key = "frost:BuffStageRewardReq:" .. sessionKey .. ":" .. requireSequence(head)
      .. ":" .. tostring(msg.rewardStage) .. ":" .. tostring(msg.rewardId)
    local _, result = store.settle_once(key, function(profile)
      local current = state(profile)
      local rewards = {}
      local stage
      if msg.rewardStage == 0 then
        local chapter = requireConfig(current.chapterId, "BaseChapter")
        if chapter.challenge_condition ~= msg.rewardId or current.chapterTarget ~= 1 then
          error("霜冻章节目标尚未完成或已领取：" .. tostring(msg.rewardId))
        end
        current.chapterTarget = 2
      else
        stage = getStage(current, msg.rewardStage)
        if not stage then
          error("霜冻领奖关卡不存在：" .. tostring(msg.rewardStage))
        end
        local config = requireConfig(msg.rewardStage, "BaseStage")
        local found = false
        for _, targetId in ipairs(config.challenge_condition or {}) do
          found = found or targetId == msg.rewardId
        end
        if not found or mapGet(stage.targets, msg.rewardId) ~= 1 then
          error("霜冻目标尚未完成或已领取：" .. tostring(msg.rewardId))
        end
        stage.targets[msg.rewardId] = 2
      end
      local challenge = requireConfig(msg.rewardId, "BaseStageChallenge")
      for _, text in ipairs(challenge.reward or {}) do
        local tupleType, itemId, count = tostring(text):match("^(%d+):(%d+):(%d+)$")
        if tonumber(tupleType) ~= TUPLE_TYPE_ITEM then
          error("不支持的霜冻奖励类型：" .. tostring(text))
        end
        itemId, count = tonumber(itemId), tonumber(count)
        if not itemId or not count or itemId < 1 or count < 1 then
          error("霜冻奖励数值无效：" .. tostring(text))
        end
        requireConfig(itemId, "BaseItem")
        local previousCount = 0
        for _, item in ipairs(profile.items or {}) do
          if item.itemId == itemId then
            previousCount = previousCount + (item.count or 0)
          end
        end
        local item = grantItem(profile, itemId, count)
        table.insert(rewards, {
          item = {tupleType = TUPLE_TYPE_ITEM, itemId = itemId, count = count, uid = item.itemUid},
          changeItem = {},
          isNew = previousCount == 0,
        })
      end
      profile.itemsDirty = true
      refresh(current)
      return {rewards = rewards, stage = stage and clone(stage) or nil, chapterTarget = current.chapterTarget}
    end)
    return result
  end

  return frost
end

return M
