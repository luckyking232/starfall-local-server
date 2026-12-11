local bag = require("OfflineBag")

local M = {}
local REQUEST = "FetchSceneChapterRewardReq"
local MAIN_LINE = 1
local INT32_MAX = 2147483647
local UINT32_MAX = 4294967295
local ENERGY_ID = 21000004
local ACTOR_EXP_ID = 21000005

local function refuse(reason)
  error({_offlineDisabledReason = reason}, 0)
end

local function stageInChapter(stageId, chapter)
  if type(stageId) ~= "number" or not math.tointeger(stageId) or stageId <= 0
      or type(chapter.stages) ~= "table" then return false end
  local stage = TableData.GetConfig(stageId, "BaseStage", true)
  if not stage or stage.id ~= stageId or stage.chapter_type ~= MAIN_LINE or stage.chapter_id ~= chapter.id then
    return false
  end
  for _, id in ipairs(chapter.stages) do
    if id == stageId then return true end
  end
  return false
end

local function mainlineScene(profile)
  for _, scene in ipairs(profile.sceneInfos or {}) do
    if scene.sceneType == MAIN_LINE then return scene end
  end
  refuse("本地存档缺少主线进度")
end

local function eligibleChapter(scene, chapterId)
  local chapters = TableData.GetTable("BaseChapter")
  local chapter = type(chapters) == "table" and chapters[chapterId]
  if not chapter or chapter.id ~= chapterId then refuse("缺少章节配置") end
  if chapter.type ~= MAIN_LINE then refuse("该章节不属于主线章节") end

  local rewarded = scene.rewardedChapter
  if rewarded == nil then rewarded = 0 end
  if type(rewarded) ~= "number" or not math.tointeger(rewarded) or rewarded < 0
      or (rewarded > 0 and (not chapters[rewarded] or chapters[rewarded].type ~= MAIN_LINE)) then
    refuse("存档主线进度的奖励章节无效")
  end
  if chapterId <= rewarded then refuse("该章节奖励已领取") end

  -- The minimum mainline ID after the claim marker matches GetNextRewardedChapter's sorted scan.
  local nextId
  for _, row in pairs(chapters) do
    if row.type == MAIN_LINE and row.id > rewarded and (not nextId or row.id < nextId) then nextId = row.id end
  end
  if chapterId ~= nextId then refuse("请先领取下一章可领取的主线奖励") end

  local rewardStage = chapter.chapter_reward_stage
  if not stageInChapter(rewardStage, chapter) then refuse("缺少有效的章节奖励通关关卡配置") end
  local current = chapters[scene.currentChapter]
  if not current or current.id ~= scene.currentChapter or current.type ~= MAIN_LINE
      or (scene.currentStage ~= 0 and not stageInChapter(scene.currentStage, current)) then
    refuse("存档缺少有效的主线进度")
  end
  -- This is the mainline branch of AdventureData.IsStagePassed. The shared
  -- StageInfo maps also contain failures and other scenes, so use the mainline cursor.
  if chapterId > current.id or (chapterId == current.id and scene.currentStage ~= 0 and rewardStage >= scene.currentStage) then
    refuse("章节奖励所需关卡尚未通关")
  end
  return chapter
end

local function chapterRewardList(entries)
  if type(entries) ~= "table" or #entries == 0 then refuse("章节奖项配置缺失") end
  local count = 0
  for index in pairs(entries) do
    if math.type(index) ~= "integer" or index < 1 or index > #entries then refuse("章节奖项配置无效") end
    count = count + 1
  end
  if count ~= #entries then refuse("章节奖项配置无效") end

  local rewards = {}
  for index, entry in ipairs(entries) do
    local reward, reason = bag.parse_permanent_item_reward(entry, 1, "章节奖励")
    if not reward then refuse(reason) end
    if reward.itemId == ENERGY_ID then refuse("章节体力奖品的结算规则待核对") end
    if reward.itemId == ACTOR_EXP_ID then refuse("章节账号经验奖品的结算规则待核对") end
    rewards[index] = reward
  end
  return rewards
end

function M.new(store, session, clock)
  assert(type(store) == "table" and type(store.settle_once) == "function", "章节奖励缺少事务存档")
  assert(type(session) == "number" and math.tointeger(session) and session > 0, "章节奖励会话无效")
  session = math.tointeger(session)
  local nowFn = clock or os.time
  local chapterRewards = {handlers = {}}

  chapterRewards.handlers.FetchSceneChapterRewardReq = function(msg, head)
    local sequence = type(head) == "table" and head.sequence
    assert(type(sequence) == "number" and math.tointeger(sequence) and sequence >= 0 and sequence <= UINT32_MAX,
      "章节奖励请求序号无效")
    local key = "chapterReward:" .. REQUEST .. ":" .. session .. ":" .. math.tointeger(sequence)
    local ok, appliedOrError, result = pcall(store.settle_once, key, function(profile)
      if type(msg) ~= "table" or msg.sceneType ~= MAIN_LINE then
        refuse("非主线场景的章节通关和领奖待验收")
      end
      local chapterId = msg.chapterId
      if type(chapterId) ~= "number" or not math.tointeger(chapterId) or chapterId <= 0 or chapterId > INT32_MAX then
        refuse("章节 ID 无效")
      end
      local scene = mainlineScene(profile)
      local chapter = eligibleChapter(scene, chapterId)
      local rewards = chapterRewardList(chapter.chapter_reward)
      local now = math.tointeger(nowFn())
      assert(now and now > 0, "章节奖励结算时钟无效")
      for _, reward in ipairs(rewards) do
        local row = bag.grant_permanent_item(profile, reward, now)
        reward.tupleType = 1
        reward.uid = math.tointeger(row.itemUid)
      end
      scene.rewardedChapter = chapter.id
      profile.sceneDirty = true
      profile.itemsDirty = true
      return {sceneType = MAIN_LINE, rewardedChapter = chapter.id, rewards = rewards}
    end)
    if ok then return result end
    if type(appliedOrError) == "table" and appliedOrError._offlineDisabledReason then return appliedOrError end
    error(appliedOrError, 0)
  end

  return chapterRewards
end

return M
