local M = {}

local DEFAULT_SOUND, DEFAULT_ALBUM = 70160002, 70150001
local INT32_MIN, INT32_MAX, UINT32_MAX = -0x80000000, 0x7fffffff, 0xffffffff
local storyFields = {"storyList", "staredSoundLst", "soundPlaylist"}
local writeFields = {
  OperateStarSoundReq = "staredSoundLst",
  OperateSoundPlayListReq = "soundPlaylist",
}

local function integer(value, minimum, maximum)
  local id = type(value) == "number" and math.tointeger(value)
  if id and id >= minimum and id <= maximum then return id end
end

local function sequenceId(value)
  return integer(value, 0, UINT32_MAX)
end

local function requestValues(request, msg)
  if type(msg) ~= "table" then return end
  for field in next, msg do
    if field ~= "soundId" and field ~= "opType" then return end
  end
  local soundId = integer(rawget(msg, "soundId"), 1, INT32_MAX)
  local opType = integer(rawget(msg, "opType"), 1, request == "OperateSoundPlayListReq" and 4 or 2)
  if soundId and opType then return soundId, opType end
end

local function refusal(reason)
  return {_offlineDisabledReason = reason}
end

local function refuse(reason)
  error(refusal(reason), 0)
end

local function soundExists(id)
  local config = TableData.GetConfig(id, "BaseSound", true)
  return config ~= nil and config.id == id
end

local function position(list, id)
  for index, other in ipairs(list or {}) do
    if other == id then return index end
  end
end

local function visibleSong(story, id)
  if id == DEFAULT_SOUND then
    local album = TableData.GetConfig(DEFAULT_ALBUM, "BaseSoundChapter", true)
    return album and position(album.child_ids, id)
  end
  if type(story.storyList) ~= "table" or not position(story.storyList, id) then return false end
  for _, album in pairs(TableData.GetTable("BaseSoundChapter")) do
    if position(album.child_ids, id) then return true end
  end
  return false
end

local function integerArray(list, minimum)
  if list == nil then return {} end
  if type(list) ~= "table" then return end
  local size, count = #list, 0
  for key, value in pairs(list) do
    if not integer(key, 1, size) or not integer(value, minimum, INT32_MAX) then return end
    count = count + 1
  end
  if count == size then return list end
end

local function preference(list)
  list = integerArray(list, 1)
  if not list then return end
  local seen = {}
  for _, id in ipairs(list) do
    if seen[id] or not soundExists(id) then return end
    seen[id] = true
  end
  return list
end

local function validatedStory(story)
  if type(story) ~= "table" then return nil, "既有音乐存档待核对" end
  local ids = integerArray(story.storyList, INT32_MIN)
  if not ids then return nil, "既有剧情授权待核对" end
  local favorites, playlist = preference(story.staredSoundLst), preference(story.soundPlaylist)
  if not favorites or not playlist then return nil, "既有音乐列表待核对" end
  return {storyList = ids, staredSoundLst = favorites, soundPlaylist = playlist}
end

local function mutate(profile, story, request, msg)
  local soundId, opType = requestValues(request, msg)
  if not soundId then refuse("音乐操作参数无效") end
  if not soundExists(soundId) then refuse("曲目编号无效") end
  local lists, reason = validatedStory(story)
  if not lists then refuse(reason) end
  local field = writeFields[request]
  local list = lists[field]
  local index = position(list, soundId)
  if opType == 1 then
    if not visibleSong(story, soundId) then refuse("曲目尚未解锁") end
    if index then error({unchanged = list}, 0) end
    if #list > 0 then
      refuse(field == "soundPlaylist" and "播放插入顺序待核对" or "收藏插入顺序待核对")
    end
    if field == "soundPlaylist" and soundId ~= DEFAULT_SOUND then refuse("列表首曲规则待核对") end
    list[1] = soundId
  elseif opType == 2 then
    if not index then error({unchanged = list}, 0) end
    if field == "soundPlaylist" and #list == 1 then refuse("音乐播放列表不可为空") end
    table.remove(list, index)
  else
    refuse("播放移动规则待核对")
  end
  story[field] = list
  profile.storyData = story
  profile.storyDirty, profile.storyDataDirty = true, true
  return {[field] = list}
end

local function copyFields(value)
  local copy = {}
  for key, item in pairs(value) do copy[key] = item end
  return copy
end

local function sameArray(left, right)
  if left == nil then left = {} end
  if right == nil then right = {} end
  if type(left) ~= "table" or type(right) ~= "table" then return false end
  for key, value in pairs(left) do
    if right[key] ~= value then return false end
  end
  for key in pairs(right) do
    if left[key] == nil then return false end
  end
  return true
end

function M.new(store, archive, session, slot)
  session = assert(integer(session, 1, math.maxinteger), "音乐会话无效")
  assert(type(slot) == "string" and slot:match("^[%w_%-]+$"), "音乐存档槽位无效")
  local music = {handlers = {}, sequence_id = sequenceId, request_values = requestValues}
  local noChangeReceipts = {}

  local function storySnapshot(profile)
    local story = profile.storyData
    if story == nil then story = {} end
    if type(story) ~= "table" or profile.storyDirty or profile.storyDataDirty then return story end
    local raw = archive:response("GetStoryListRsp")
    if not raw then return story end
    local archived = archive.load("GetStoryListRsp").data
    local matchesArchive = true
    -- Check nil explicitly. A saved empty or malformed value must stay visible
    -- to validation and must never be replaced with an older value.
    for _, field in ipairs(storyFields) do
      local previous = archived[field]
      if story[field] == nil then
        story[field] = type(previous) == "table" and copyFields(previous) or previous
      elseif not sameArray(story[field], previous) then
        matchesArchive = false
      end
    end
    return story, matchesArchive and raw or nil
  end

  local function readCurrent(field)
    local story, raw = storySnapshot(store.load())
    local lists, reason = validatedStory(story)
    if not lists then return refusal(reason) end
    if field then return {[field] = lists[field]} end
    return raw or lists
  end

  function music.read_story()
    return readCurrent()
  end

  local function settle(request, msg, head)
    local sequence = assert(sequenceId(type(head) == "table" and head.sequence), "音乐请求序号无效")
    local key = "music:" .. request .. ":" .. slot .. ":" .. session .. ":" .. sequence
    local ok, applied, result = pcall(store.settle_once, key, function(profile)
      -- Persisted receipts take precedence. An unchanged action can be remembered
      -- for this session without writing an independent profile revision.
      if noChangeReceipts[key] then error({unchanged = noChangeReceipts[key]}, 0) end
      return mutate(profile, storySnapshot(profile), request, msg)
    end)
    if ok then return result end
    if type(applied) == "table" then
      if applied._offlineDisabledReason then return applied end
      if applied.unchanged then
        noChangeReceipts[key] = applied.unchanged
        local field = writeFields[request]
        return {[field] = copyFields(applied.unchanged)}
      end
    end
    error(applied, 0)
  end

  music.handlers.OperateStarSoundReq = function(msg, head)
    return settle("OperateStarSoundReq", msg, head)
  end

  music.handlers.OperateSoundPlayListReq = function(msg, head)
    return settle("OperateSoundPlayListReq", msg, head)
  end

  function music.delivery_reader(request)
    local field = writeFields[request]
    if field then
      return function() return readCurrent(field) end
    end
  end

  return music
end

return M
