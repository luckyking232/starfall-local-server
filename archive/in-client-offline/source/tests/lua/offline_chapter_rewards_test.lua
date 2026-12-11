local root, game, case = arg[1], arg[2], arg[3]
package.path = game .. "/?.lua;" .. root .. "/patches/lua/?.lua;" .. package.path
Json = require("Json")
TableData = require("TableData")

local files, writes = {}, 0
Application = {persistentDataPath = "/memory"}
CS = {System = {IO = {Directory = {CreateDirectory = function() end}, File = {
  Exists = function(path) return files[path] ~= nil end,
  ReadAllText = function(path) return assert(files[path]) end,
  WriteAllText = function(path, content) files[path] = content; writes = writes + 1 end,
  Copy = function(source, target) files[target] = assert(files[source]) end,
  Delete = function(path) files[path] = nil end,
}}}}

local Profile = require("OfflineProfile")
local store = Profile.new_store(case)
local profilePath = Application.persistentDataPath .. "/StarfallOffline/" .. case .. "/profile.json"
local uin, uid, now = 9007199254741011, 9007199254741090, 1796703000
local chapterId, lastStage = 50000101, 50110109
local ok, ChapterRewards = pcall(require, "OfflineChapterRewards")
assert(ok, "chapter reward transaction module is missing")
local function handler(profileStore, session, clock)
  return ChapterRewards.new(profileStore, session or 7, clock or function() return now end)
    .handlers.FetchSceneChapterRewardReq
end

local function eq(actual, expected, label)
  assert(actual == expected, (label or "value") .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function seed(scene, items, extra, profileStore)
  local profile = {
    actor = {uin = uin, level = 22}, items = items or {}, nextItemUid = uid,
    sceneInfos = {scene}, teams = {{teamId = 1, cardIds = {123}}},
    energyTime = {lastRecoverStamp = now - 3600},
  }
  for key, value in pairs(extra or {}) do profile[key] = value end
  (profileStore or store).save(profile)
end

local function scene(chapter, stage, rewarded)
  return {sceneType = 1, currentChapter = chapter, currentStage = stage, currentStageOpen = true,
    rewardedChapter = rewarded, curChapterInfo = {chapterId = chapter, stages = {}, stageOpenProgress = stage}}
end

local function item(n, id, count, expiry, owner)
  return {itemUid = uid + n, itemId = id, count = count, expireStamp = expiry or 0, uin = owner or uin}
end

local function request(id, sceneType)
  return {sceneType = sceneType or 1, chapterId = id or chapterId}
end

local function reject(call, msg, sequence, reason)
  local before, revision, previousWrites = files[profilePath], store.revision(), writes
  local success, result = pcall(call, msg, {sequence = sequence})
  if reason then
    assert(success and result._offlineDisabledReason and result._offlineDisabledReason:find(reason, 1, true),
      "missing precise rejection: " .. reason)
  else
    assert(not success, "invalid request unexpectedly succeeded")
  end
  eq(store.revision(), revision, "rejected revision")
  eq(writes, previousWrites, "rejection did not attempt a write")
  eq(files[profilePath], before, "rejected profile including receipts and time")
end

local function total(profile, id)
  local count = 0
  for _, row in ipairs(profile.items) do
    if row.itemId == id and row.uin == uin and row.expireStamp == 0 then count = count + row.count end
  end
  return count
end

local function checkRewards(result, chapter, expectedGold)
  eq(result.sceneType, 1, "response scene")
  eq(result.rewardedChapter, chapter, "response chapter")
  eq(#result.rewards, 3, "complete chapter reward")
  local expected = {{21000001, 500}, {21000003, expectedGold or 20000}, {21010001, 10000}}
  for index, tuple in ipairs(result.rewards) do
    eq(tuple.tupleType, 1, "ordinary ItemTuple")
    eq(tuple.itemId, expected[index][1], "original item ID")
    eq(tuple.count, expected[index][2], "original amount")
    assert(math.type(tuple.uid) == "integer" and tuple.uid > 2^53, "reward UID lost precision")
  end
end

local call = handler(store)
if case == "unpassed" then
  local current = scene(chapterId, lastStage, 0)
  local failure = {stageId = lastStage, sceneType = 1, chapterId = chapterId, hpPercent = 0}
  current.curChapterInfo.stages = {failure}
  seed(current, {}, {stageInfos = {[tostring(lastStage)] = failure}})
  reject(call, request(), 3, "尚未通关")
elseif case == "crossed" then
  seed(scene(chapterId, lastStage, 0), {item(-2, 21000004, 100), item(-1, 21000001, 9)})
  ActorData = {UpdateActorInfo = function() end, SaveItemData = function() end}
  UIMgr = {SendBroadcastMessage = function() end}
  WindowMsgEnum = {Common = {E_MSG_ITEM_CHANGE = "items"}}
  local battle = require("OfflineBattle").new(store)
  local first = battle.handlers.ChallengeStageReq({sceneType = 1, stageId = lastStage, win = true})
  eq(first.FirstItemDrops[1].count, 200, "original chapter-end first clear is independent")
  local before, revision = store.load(), store.revision()
  local result = call(request(), {sequence = 4})
  checkRewards(result, chapterId)
  local after = store.load()
  for _, reward in ipairs(result.rewards) do
    eq(total(after, reward.itemId) - total(before, reward.itemId), reward.count, "chapter reward balance delta")
  end
  eq(after.sceneInfos[1].currentChapter, 50000102, "next chapter preserved")
  eq(after.sceneInfos[1].currentStage, 50110201, "next chapter's starting stage preserved")
  eq(after.sceneInfos[1].rewardedChapter, chapterId)
  assert(after.sceneDirty and after.itemsDirty, "archive replay must use updated scene and items")
  eq(after.teams[1].cardIds[1], 123, "formation preserved")
  eq(after.battleResults["plot:1:50110109"].FirstItemDrops[1].count, 200, "battle receipt preserved")
  eq(after.energyTime.lastRecoverStamp, before.energyTime.lastRecoverStamp, "energy clock preserved")
  eq(store.revision(), revision + 1, "one write for inventory, scene and receipt")
elseif case == "replay" then
  seed(scene(50000102, 50110201, 0))
  local first = call(request(), {sequence = 4294967295.0})
  checkRewards(first, chapterId)
  local snapshot, revision, previousWrites = files[profilePath], store.revision(), writes
  local rebooted = Profile.new_store(case)
  local replay = handler(rebooted, 7.0, function() error("already settled") end)
  local old = replay(request(50000301, 11), {sequence = 4294967295})
  checkRewards(old, chapterId)
  eq(old.rewards[3].uid, first.rewards[3].uid, "exact UID survived a reload")
  eq(writes, previousWrites, "replay did not attempt a write")
  eq(files[profilePath], snapshot, "replay did not change persisted bytes")
  eq(rebooted.revision(), revision)
  assert(rebooted.load().processed_transactions["chapterReward:FetchSceneChapterRewardReq:7:4294967295"])
  reject(call, request(), 0, "已领取")
  reject(handler(rebooted, 8), request(), 4294967295, "已领取")
  reject(call, request(), 4294967296)
  reject(call, request(), "4294967295")
  reject(call, request(), 1.5)
  local separate = Profile.new_store("another-chapter-rewards-slot")
  seed(scene(50000102, 50110201, 0), nil, nil, separate)
  checkRewards(handler(separate)(request(), {sequence = 4294967295}), chapterId)
  eq(total(separate.load(), 21000001), 500, "same receipt key is independent across slots")
elseif case == "ordering" then
  seed(scene(50000103, 50110301, 0))
  reject(call, request(50000102), 5, "下一章")
  reject(call, request(chapterId, 2), 6, "场景")
  reject(call, request(50000201), 7, "主线章节")
  reject(call, request(50000999), 8, "章节配置")
  checkRewards(call(request(), {sequence = 5}), chapterId)
elseif case == "provenance" then
  local frostRecord = {stageId = lastStage, sceneType = 8, chapterId = chapterId, hpPercent = 10000}
  seed(scene(chapterId, lastStage, 0), {}, {passedStages = {[tostring(lastStage)] = true},
    stageInfos = {[tostring(lastStage)] = frostRecord}})
  reject(call, request(), 1, "尚未通关")
  seed(scene(50000102, 50120101, 0))
  reject(call, request(), 1, "主线进度")
  seed(scene(50000201, 0, 0))
  reject(call, request(), 1, "主线进度")
elseif case == "foreign-battle" then
  seed(scene(chapterId, lastStage, 0), {item(-1, 21000004, 100)})
  reject(call, request(), 1, "尚未通关")
  ActorData = {UpdateActorInfo = function() end, SaveItemData = function() end}
  UIMgr = {SendBroadcastMessage = function() end}
  WindowMsgEnum = {Common = {E_MSG_ITEM_CHANGE = "items"}}
  local battle = require("OfflineBattle").new(store)
  local foreignStage = TableData.GetConfig(50130105, "BaseStage")
  eq(foreignStage.chapter_type, 11, "original resource chapter type")
  local msg = {seqId = 74, sceneType = 1, stageId = foreignStage.id, win = true, battleData = {killMobCount = 2}}
  local before, revision, previousWrites = files[profilePath], store.revision(), writes
  local settled, reason = pcall(battle.handlers.ChallengeStageReq, msg)
  local cursor = store.load().sceneInfos[1].currentStage
  local claim = call(request(), {sequence = 1})
  assert(not settled, "foreign battle was accepted: mainline cursor=" .. cursor
    .. ", claimed chapter=" .. tostring(claim.rewardedChapter))
  assert(tostring(reason):find("不属于请求场景", 1, true), "unexpected battle rejection")
  assert(claim._offlineDisabledReason and claim._offlineDisabledReason:find("尚未通关", 1, true),
    "foreign battle must not make the chapter award available")
  eq(writes, previousWrites, "battle and chapter rejection did not attempt any write")
  eq(files[profilePath], before, "progress, awards and acknowledgements persisted no changes")
  eq(store.revision(), revision, "battle and chapter rejection revision")
elseif case == "legacy-battle-replay" then
  local legacy = {stageId = 50130105, sceneType = 1, win = true, FirstItemDrops = {{itemId = 21000002, count = 1}}}
  seed(scene(chapterId, lastStage, 0), {}, {battleResults = {["74"] = legacy}})
  local reopened = Profile.new_store(case)
  local battle = require("OfflineBattle").new(reopened)
  local revision, previousWrites = reopened.revision(), writes
  local receipt = battle.handlers.ChallengeStageReq({seqId = 74, sceneType = 1, stageId = 50130105,
    win = true, battleData = {killMobCount = 2}})
  eq(receipt.FirstItemDrops[1].itemId, 21000002, "original stored receipt replays before scene validation")
  eq(reopened.revision(), revision)
  eq(writes, previousWrites, "legacy receipt replay leaves persisted progress and inventory untouched")
elseif case == "terminal" then
  seed(scene(50000125, 0, 50000124))
  checkRewards(call(request(50000125), {sequence = 1}), 50000125, 10000)
  eq(store.load().sceneInfos[1].currentStage, 0, "terminal cursor preserved")
elseif case == "old-archive" then
  seed(scene(50000103, 50110301, chapterId), {}, {archiveImported = true})
  reject(call, request(), 1, "已领取")
  local result = call(request(50000102), {sequence = 1})
  eq(result.rewardedChapter, 50000102, "old claim marker advances to the next chapter")
  eq(result.rewards[1].count, 500)
  eq(total(store.load(), 21000001), 500)
elseif case == "invalid-reward" then
  seed(scene(50000102, 50110201, 0))
  local row = TableData.GetConfig(chapterId, "BaseChapter")
  local realRewards = row.chapter_reward
  local good = realRewards[1]
  local invalid = {
    {{good, "not-an-item-tuple"}, "奖项配置"},
    {{good, "1:21999999:100"}, "物品配置缺失"},
    {{good, "2:10000101:1"}, "实体创建与重复转换"},
    {{good, "1:21110003:1"}, "限期奖品"},
    {{good, "1:21000003:2147483648"}, "ItemTuple"},
    {{good, [3] = realRewards[3]}, "奖项配置"},
    {{good, "1:21000004:10"}, "体力奖品"},
  }
  for _, sample in ipairs(invalid) do
    row.chapter_reward = sample[1]
    reject(call, request(), 1, sample[2])
  end
  row.chapter_reward = realRewards
  local realStage = row.chapter_reward_stage
  row.chapter_reward_stage = 50120101
  reject(call, request(), 1, "通关关卡配置")
  row.chapter_reward_stage = realStage
  checkRewards(call(request(), {sequence = 1}), chapterId)
elseif case == "ownership" then
  seed(scene(50000102, 50110201), {
    item(1, 21000001, 41, 0, uin + 1), item(2, 21000001, 73, now - 1),
    item(3, 21000001, 19, now + 1), item(4, 21000003, 17),
    item(5, 21010001, 0),
  })
  local result = call(request(), {sequence = 1})
  checkRewards(result, chapterId)
  eq(result.rewards[1].uid, uid + 6, "allocation skipped all occupied UIDs")
  eq(result.rewards[2].uid, uid + 4, "existing valid permanent stack reused exactly")
  eq(result.rewards[3].uid, uid + 7, "depleted stack not reused")
  local rows = store.load().items
  eq(rows[1].count, 41, "foreign stack preserved")
  eq(rows[1].uin, uin + 1, "foreign 64-bit owner preserved")
  eq(rows[2].count, 73, "expired stack preserved")
  eq(rows[3].count, 19, "unexpired limited stack preserved")
  eq(rows[4].count, 20017, "only owned permanent stack incremented")
  eq(rows[5].count, 0, "depleted stack preserved")
  eq(rows[6].uin, uin, "exact 64-bit award owner")
  eq(rows[6].itemUid, uid + 6, "exact 64-bit persisted award UID")
elseif case == "transaction-rollback" then
  seed(scene(50000102, 50110201, 0), {item(-1, 21000001, 4)}, {nextItemUid = math.maxinteger})
  reject(call, request(), 1)
elseif case == "configuration" then
  local chapters = TableData.GetTable("BaseChapter")
  local checked = 0
  for _, row in pairs(chapters) do
    if row.type == 1 then
      seed(scene(row.id, 0, row.pre))
      local response = call(request(row.id), {sequence = row.id})
      eq(response.rewardedChapter, row.id, "every original mainline chapter is supported")
      eq(#response.rewards, #row.chapter_reward, "every original reward is returned")
      for index, reward in ipairs(response.rewards) do
        eq(table.concat({reward.tupleType, reward.itemId, reward.count}, ":"), row.chapter_reward[index])
      end
      checked = checked + 1
    end
  end
  eq(checked, 25, "mainline chapter count in the original configuration")
else
  error("unknown chapter reward test case")
end

print("OFFLINE_CHAPTER_REWARDS_OK " .. case)
