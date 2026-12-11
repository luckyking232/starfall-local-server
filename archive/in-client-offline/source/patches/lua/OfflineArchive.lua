local pb = require("pb")
local M = {}

local snapshots = {
  {response = "GetItemsRsp", field = "items", key = "items"},
  {response = "GetAllBadgesRsp", field = "badges", key = "badges"},
  {response = "GetCardAllTeamRsp", field = "teams", key = "teams"},
  {response = "GetAllCardFashionRsp", field = "ownFashions", key = "ownFashions"},
  {response = "GetAllShowFashionRsp", field = "fashionIds", key = "fashionIds"},
  {response = "GetSelfDetailInfoRsp", field = "selfDetail"},
  {response = "GetGuideProgressRsp", field = "finishedGuides", key = "finishedGuides"},
  {response = "GetCardClickedStoryEventsRsp", field = "infos", key = "infos", alternateDirty = "storyEventsDirty"},
  {response = "GetAllFinishedPlotsRsp", field = "plotIdLst", key = "plotIdLst"},
  {response = "GetStoryListRsp", field = "storyData", alternateDirty = "storyDirty", preserveExisting = true},
  {response = "GetCommonTaskInfoRsp", field = "commonTask"},
  {response = "GetSupplyInfoRsp", field = "supply"},
  {response = "GetActivityAllRsp", field = "activityAll"},
  {response = "GetStoryMonsterListRsp", field = "storyMonster"},
  {response = "GetSealWearInfoRsp", field = "wearInfos", key = "wearInfos"},
  {response = "GetGachaInfoRsp", field = "gachaInfo"},
  {response = "GetActorSignInRsp", field = "actorSignIn"},
  {response = "GetFeatureScheduleRsp", field = "featureSchedule"},
  {response = "GetManorInfoSimpleRsp", field = "manorSimple"},
  {response = "GetWorldBossAllInfoRsp", field = "worldBoss"},
  {response = "ArenaGetAllRsp", field = "arenaInfo"},
  {response = "GetShopInfoRsp", field = "shopList", key = "shopList"},
}

local chapterResponses = {
  "GetChapterStageRsp",
  "GetChapterStage50000102Rsp",
  "GetChapterStage50000103Rsp",
  "GetChapterStage50000202Rsp",
}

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

function M.new(root)
  assert(type(root) == "string" and #root > 0, "归档路径无效")
  local archive = {available = false}
  local records = {}

  local aliases = {
    GetSceneInfoHomeRsp = "GetSceneInfoRsp",
    GetChapterStage50000102Rsp = "GetChapterStageRsp",
    GetChapterStage50000103Rsp = "GetChapterStageRsp",
    GetChapterStage50000202Rsp = "GetChapterStageRsp",
  }
  local function load(name)
    if type(name) ~= "string" or not name:match("^%u%w+Rsp$") then
      error("归档响应名称无效")
    end
    if records[name] == false then
      return nil
    end
    if records[name] then
      return records[name]
    end
    local file = io.open(root .. "/" .. name .. ".pb", "rb")
    if not file then
      records[name] = false
      return nil
    end
    local body = file:read("a")
    file:close()
    local data = pb.decode(aliases[name] or name, body)
    if type(data) ~= "table" then
      error("归档响应无法解码：" .. name)
    end
    records[name] = {body = body, data = data}
    return records[name]
  end

  archive.load = load
  local enter = load("EnterGameRsp")
  local scene = load("GetSceneInfoRsp")
  local cards = load("GetAllCardsRsp")
  archive.available = not not (
    enter and enter.data.actorExist == true and type(enter.data.actor) == "table"
    and scene and type(scene.data.sceneInfos) == "table"
    and scene.data.sceneInfos[1] and type(scene.data.sceneInfos[1].curChapterInfo) == "table"
    and cards and type(cards.data.cardList) == "table" and #cards.data.cardList > 0
  )

  archive.active = archive.available

  function archive:response(name)
    if not self.active then
      return nil
    end
    local record = load(name)
    if not record then
      return nil
    end
    return {_offlineRawBody = record.body}
  end

  function archive:chapter_response(chapterId)
    if not self.active then
      return nil
    end
    local id = math.tointeger(chapterId)
    if not id then
      error("章节 ID 无效")
    end
    local name = id == 50000101 and "GetChapterStageRsp" or "GetChapterStage" .. id .. "Rsp"
    local record = load(name)
    if not record then
      return nil
    end
    return {_offlineRawBody = record.body}
  end

  local function merge_home(profile)
    local home = load("GetSceneInfoHomeRsp")
    if not home or profile.archiveHomeImported then
      return false
    end
    if type(home.data.sceneInfos) ~= "table" then
      error("补充归档缺少场景")
    end
    local scenes = {}
    for _, info in ipairs(profile.sceneInfos or {}) do
      scenes[info.sceneType] = info
    end
    for _, info in ipairs(home.data.sceneInfos) do
      if scenes[info.sceneType] == nil then
        scenes[info.sceneType] = clone(info)
      end
    end
    profile.sceneInfos = {}
    for _, info in pairs(scenes) do
      table.insert(profile.sceneInfos, info)
    end
    table.sort(profile.sceneInfos, function(a, b) return a.sceneType < b.sceneType end)
    profile.archiveHomeImported = true
    return true
  end

  local function merge_snapshots(profile)
    local changed = false
    local migrating = profile.archiveExtendedImported ~= true
    for _, snapshot in ipairs(snapshots) do
      if ((migrating and not snapshot.preserveExisting) or profile[snapshot.field] == nil)
          and profile[snapshot.field .. "Dirty"] ~= true
          and profile[snapshot.alternateDirty] ~= true then
        local record = load(snapshot.response)
        if record then
          local value = record.data
          if snapshot.key then
            value = value[snapshot.key]
          end
          if value ~= nil then
            profile[snapshot.field] = clone(value)
            changed = true
          end
        end
      end
    end
    if migrating then
      profile.archiveExtendedImported = true
      changed = true
    end
    return changed
  end

  local function merge_chapters(profile)
    if profile.chapterDirty == true then
      return false
    end
    local changed = false
    for _, name in ipairs(chapterResponses) do
      local record = load(name)
      for _, chapter in ipairs(record and record.data.sceneChapters or {}) do
        local id = chapter.chapterId
        if type(id) == "number" then
          local chapters = profile.chapters
          if chapters == nil or (chapters[id] == nil and chapters[tostring(id)] == nil) then
            profile.chapters = chapters or {}
            profile.chapters[id] = clone(chapter)
            changed = true
          end
        end
      end
    end
    return changed
  end

  function archive:seed_profile(profile)
    if not self.available then
      error("归档不完整，不能建立账号存档")
    end
    local changed = false
    if not profile.archiveImported then
      profile.actor = clone(enter.data.actor)
      profile.sceneInfos = clone(scene.data.sceneInfos)
      profile.cardList = clone(cards.data.cardList)
      profile.archiveImported = true
      changed = true
    end
    if merge_home(profile) then
      changed = true
    end
    if merge_snapshots(profile) then
      changed = true
    end
    if merge_chapters(profile) then
      changed = true
    end
    return profile, changed
  end

  function archive:seed_research_profile(profile)
    local changed = false
    local scene = (profile.sceneInfos or {})[1]
    if scene and scene.sceneType == 1 and scene.currentChapter == 50000101 and not profile.researchChapterImported then
      local record = load("GetChapterStageRsp")
      local chapter
      for _, candidate in ipairs(record and record.data.sceneChapters or {}) do
        if candidate.chapterId == 50000101 then
          chapter = clone(candidate)
          break
        end
      end
      if not chapter then
        error("研究档缺少第一章归档")
      end
      local target = scene.currentStage or 50110102
      local stages = {}
      for _, stage in ipairs(chapter.stages or {}) do
        if stage.stageId < target then
          stage.uin = profile.actor.uin
          table.insert(stages, stage)
        end
      end
      chapter.stages = stages
      chapter.stageOpenProgress = target
      scene.curChapterInfo = chapter
      profile.researchChapterImported = true
      changed = true
    end
    if merge_home(profile) then
      changed = true
    end
    return changed
  end

  return archive
end

return M
