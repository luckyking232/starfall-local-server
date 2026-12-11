local M = {}

local MAP_ID = 75000001
local EVENT_ID = 76900001
local DISPATCH_EVENT_ID = 76201103
local FEATURE_ID = 10305
local EVENT_TYPE = 11
local ENTRY_ASSET = "Assets/Art/Effects/Prefab/UI_prefab/Expedition/FX_ui_expedition_icon_normal.prefab"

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

local function findChapter(sceneType)
  for _, config in pairs(TableData.GetTable("BaseChapter")) do
    if config.type == sceneType and config.stages and config.stages[1] then
      return config
    end
  end
  error("本地重建探索缺少真实章节配置：" .. tostring(sceneType))
end

function M.new(store, oldPlayer)
  if type(store) ~= "table" or type(store.load) ~= "function" or type(store.save) ~= "function" then
    error("OfflineExploration 需要本地存档 store")
  end
  local exploration = {
    handlers = {},
    localSimulation = true,
    reconstructed = true,
    entryEventId = EVENT_ID,
  }
  local configured = false
  local entryGridId
  local entryCoordinate
  local dispatchGridId
  local dispatchCoordinate

  local function configure()
    if configured then
      return
    end
    local map = assert(TableData.GetConfig(MAP_ID, "BaseManorMap"), "本地重建探索缺少地图配置")
    local spawnGridId = assert(map.first_site and map.first_site[1], "本地重建探索缺少出生格")
    local spawnGrid = assert(TableData.GetConfig(spawnGridId, "BaseManorGrid"), "本地重建探索缺少出生格坐标")
    entryCoordinate = assert(spawnGrid.coordinate and spawnGrid.coordinate[1], "本地重建探索出生格坐标为空")
    local grids = TableData.GetTable("BaseManorGrid")
    local existingGrid = grids[75900001]
    if existingGrid and not (existingGrid.localSimulation == true and existingGrid.reconstructed == true) then
      error("本地重建探索位置 ID 冲突：75900001")
    end
    grids[75900001] = {
      id = 75900001,
      map_id = MAP_ID,
      coordinate = {entryCoordinate},
      show_site = entryCoordinate,
      localSimulation = true,
      reconstructed = true,
    }
    entryGridId = 75900001
    local events = TableData.GetTable("BaseManorEvent")
    local existing = events[EVENT_ID]
    if existing and not (existing.localSimulation == true and existing.reconstructed == true
        and existing.type == EVENT_TYPE and existing.map_id == MAP_ID) then
      error("本地重建探索事件 ID 冲突：" .. tostring(EVENT_ID))
    end
    events[EVENT_ID] = {
      id = EVENT_ID,
      map_id = MAP_ID,
      type = EVENT_TYPE,
      reset_type = 0,
      resist = 0,
      site = entryGridId,
      map_sub_id = 1,
      map_icon_type = 6,
      spd = ENTRY_ASSET,
      name = function() return "远征入口（本地重建）" end,
      des = function() return "使用原客户端资源，非线上原始探索" end,
      tips = function() return "前往本地重建远征" end,
      localSimulation = true,
      reconstructed = true,
    }
    local dispatchEvent = assert(TableData.GetConfig(DISPATCH_EVENT_ID, "BaseManorEvent"), "缺少原探索挂机事件")
    assert(dispatchEvent.type == 18 and dispatchEvent.map_id == MAP_ID, "探索挂机事件类型或地图不符")
    dispatchGridId = dispatchEvent.site
    local dispatchGrid = assert(TableData.GetConfig(dispatchGridId, "BaseManorGrid"), "探索挂机地图格不存在")
    dispatchCoordinate = assert(dispatchGrid.coordinate and dispatchGrid.coordinate[1], "探索挂机坐标为空")
    configured = true
  end

  local function state(profile)
    local current = profile.manorExploration
    if not current or current.localSimulation ~= true or current.reconstructed ~= true then
      error("本地重建探索存档缺少 localSimulation/reconstructed 标记")
    end
    return current
  end

  local function initializeTide(profile, current)
    profile.sceneInfos = profile.sceneInfos or {}
    current.tidePeriods = current.tidePeriods or {}
    local now = os.time()
    for _, sceneType in ipairs({61, 62, 63}) do
      local chapter = findChapter(sceneType)
      local period = current.tidePeriods[sceneType]
      if not period or not period.closeStamp or period.closeStamp <= now then
        period = {openStamp = now - 1, closeStamp = now + 30 * 86400}
        current.tidePeriods[sceneType] = period
      end
      local found
      for _, info in ipairs(profile.sceneInfos) do
        if info.sceneType == sceneType then
          found = info
          break
        end
      end
      if found then
        found.unlocked = true
        found.inOpenTime = true
        found.sceneOpenStamp = period.openStamp
        found.sceneCloseStamp = period.closeStamp
        found.localSimulation = true
        found.maxStageId = found.maxStageId or chapter.stages[#chapter.stages]
      else
        table.insert(profile.sceneInfos, {
          sceneType = sceneType,
          currentChapter = chapter.id,
          unlocked = true,
          inOpenTime = true,
          totalPassed = 0,
          currentStage = chapter.stages[1],
          rewardedChapter = 0,
          currentStageOpen = true,
          curChapterInfo = {chapterId = chapter.id, stages = {}, stageOpenProgress = chapter.stages[1]},
          sceneOpenStamp = period.openStamp,
          sceneCloseStamp = period.closeStamp,
          rewardedStages = {},
          maxStageId = chapter.stages[#chapter.stages],
          localSimulation = true,
        })
      end
    end
  end

  function exploration.initialize_profile()
    configure()
    local profile = store.load()
    if not profile or not profile.actor then
      error("没有可初始化的本地重建探索存档")
    end
    if not profile.manorExploration then
      profile.manorExploration = {
        localSimulation = true,
        reconstructed = true,
        entryMode = oldPlayer == true and "local_reconstructed" or "progression",
        mapId = MAP_ID,
        coordinate = entryCoordinate,
        mapLevel = 1,
        tokenConsumeCount = 0,
        shopFreeCount = 0,
        rookieFinished = oldPlayer == true,
        rookieReward = false,
        reports = 0,
      }
    end
    local current = state(profile)
    current.entryMode = current.entryMode or (oldPlayer == true and "local_reconstructed" or "progression")
    current.mapId = current.mapId or MAP_ID
    current.coordinate = current.coordinate or entryCoordinate
    current.mapLevel = current.mapLevel or 1
    current.tokenConsumeCount = current.tokenConsumeCount or 0
    current.shopFreeCount = current.shopFreeCount or 0
    if current.rookieFinished == nil then
      current.rookieFinished = oldPlayer == true
    end
    current.rookieReward = current.rookieReward == true
    current.reports = current.reports or 0
    if not current.featureEndStamp or current.featureEndStamp <= os.time() then
      current.featureEndStamp = os.time() + 30 * 86400
    end
    initializeTide(profile, current)
    store.save(profile)
    return current
  end

  local function manorInfo(profile)
    local current = state(profile)
    return {
      uin = profile.actor.uin,
      mapId = MAP_ID,
      coordinate = current.coordinate,
      mapLevel = current.mapLevel,
      tokenConsumeCount = current.tokenConsumeCount,
      shopFreeCount = current.shopFreeCount,
      rookieFinished = current.rookieFinished,
      rookieReward = current.rookieReward,
      guildWarCoordinate = current.coordinate,
      actCoordinates = {},
    }
  end

  local function staticEvent(profile, eventId, gridId, coordinate)
    return {
      uin = profile.actor.uin,
      eventId = eventId,
      mapId = MAP_ID,
      gridId = gridId,
      plotNodeId = 0,
      plotNodeStamp = 0,
      nextPlotNodeId = 0,
      coordinate = coordinate,
      resetStamp = 0,
      finishStamp = 0,
      processTimes = 0,
      progress = {},
      parentId = 0,
      parameter = "",
      finishedStoryId = {},
      options = {},
      coordinateVersion = 0,
      nextResetStamp = 0,
      suspend = false,
      eventType = 0,
    }
  end

  local function entryEvent(profile)
    return staticEvent(profile, EVENT_ID, entryGridId, entryCoordinate)
  end

  local function dispatchEvent(profile)
    return staticEvent(profile, DISPATCH_EVENT_ID, dispatchGridId, dispatchCoordinate)
  end

  local function featureSchedules(current)
    return {
      {eventType = 4, open = true, startTime = 0, endTime = current.featureEndStamp},
      {eventType = 15, open = true, startTime = 0, endTime = current.featureEndStamp},
    }
  end

  exploration.handlers.GetManorInfoReq = function(msg)
    if type(msg) ~= "table" or msg.mapId ~= MAP_ID then
      error("本地重建探索暂不支持地图：" .. tostring(msg and msg.mapId))
    end
    configure()
    local profile = store.load()
    local current = state(profile)
    if current.entryMode == "local_reconstructed" then
      assert(ActorData and type(ActorData.UpdateOpenFeature) == "function", "原客户端缺少功能开放接口")
      ActorData.UpdateOpenFeature({FEATURE_ID})
    end
    if not exploration.noticeShown and FloatTipsUtil and FloatTipsUtil.ShowWarnTips then
      FloatTipsUtil.ShowWarnTips("本地重建探索：当前开放远征入口，非服务器原始地图进度")
      exploration.noticeShown = true
    end
    return {
      manorInfo = manorInfo(profile),
      allEvents = {entryEvent(profile), dispatchEvent(profile)},
      actionValueRecoverStamp = 0,
      plotValueRecoverStamp = 0,
      featureSchedules = featureSchedules(current),
    }
  end

  exploration.handlers.GetManorFeatureScheduleReq = function(_msg)
    return {featureSchedules = featureSchedules(state(store.load()))}
  end

  local function matchesResidentGrid(msg, eventId, gridId)
    if msg.gridId == gridId then
      return true
    end
    local config = assert(TableData.GetConfig(eventId, "BaseManorEvent"), "探索事件配置不存在")
    return msg.gridId == nil and config.site == gridId and msg.mapSubId == config.map_sub_id
  end

  exploration.handlers.ManorTriggerEventReq = function(msg)
    if type(msg) ~= "table" then
      error("探索事件请求为空")
    end
    configure()
    local profile = store.load()
    local response = {actionValueRecoverStamp = 0, plotValueRecoverStamp = 0}
    if msg.eventId == EVENT_ID and matchesResidentGrid(msg, EVENT_ID, entryGridId) then
      response.event = entryEvent(profile)
      return response
    elseif msg.eventId == DISPATCH_EVENT_ID and matchesResidentGrid(msg, DISPATCH_EVENT_ID, dispatchGridId) then
      response.event = dispatchEvent(profile)
      return response
    end
    error("不支持的探索事件或地图格：" .. tostring(msg.eventId) .. " / " .. tostring(msg.gridId))
  end

  exploration.handlers.ManorReportPositionReq = function(msg)
    if type(msg) ~= "table" or msg.mapId ~= MAP_ID then
      error("本地重建探索暂不支持地图：" .. tostring(msg and msg.mapId))
    end
    if type(msg.coordinate) ~= "string" then
      error("探索坐标格式无效")
    end
    local xText, yText = msg.coordinate:match("^(-?%d+):(-?%d+)$")
    local x, y = tonumber(xText), tonumber(yText)
    if not x or not y or math.abs(x) > 10000 or math.abs(y) > 10000 then
      error("探索坐标格式无效：" .. tostring(msg.coordinate))
    end
    local profile = store.load()
    local current = state(profile)
    local coordinate = string.format("%d:%d", x, y)
    if current.coordinate ~= coordinate then
      current.coordinate = coordinate
      current.reports = (current.reports or 0) + 1
      store.save(profile)
    end
    return {}
  end

  return exploration
end

return M
