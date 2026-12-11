local root = arg[1]
package.path = root .. "/patches/lua/?.lua;" .. package.path

local function clone(value, seen)
  if type(value) ~= "table" then return value end
  seen = seen or {}
  if seen[value] then return seen[value] end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do result[clone(key, seen)] = clone(item, seen) end
  return result
end

local savedProfile = {
  actor = {uin = 10001, name = "单机玩家", level = 1, exp = 0},
  items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0}},
  nextItemUid = 100000,
  cardList = {},
  badges = {},
  teams = {},
  sceneInfos = {
    {sceneType = 1, currentChapter = 50000101, unlocked = true, inOpenTime = true, totalPassed = 1, currentStage = 50110102, rewardedChapter = 0,
      curChapterInfo = {chapterId = 50000101, stageOpenProgress = 50110102, stages = {
        {uin = 10001, stageId = 50110101, sceneType = 1, chapterId = 50000101}
      }}
    },
    {sceneType = 2, currentChapter = 50000202, currentStage = 50120201, curChapterInfo = {chapterId = 50000202, stages = {}}}
  },
  nextBattleSeqId = 1,
  processed_battles = {},
  battleResults = {},
}
local store = {}
store.load = function() return clone(savedProfile) end
store.save = function(profile)
  savedProfile = clone(profile)
  return 1
end
store.settle_once = function(key, mutator)
  key = tostring(key)
  savedProfile.processed_transactions = savedProfile.processed_transactions or {}
  local receipt = savedProfile.processed_transactions[key]
  if receipt then return false, clone(receipt.result) end
  local previous = clone(savedProfile)
  local ok, result = pcall(function()
    local value = mutator(savedProfile)
    savedProfile.processed_transactions[key] = {settled_at = 1, result = clone(value)}
    store.save(savedProfile)
    return value
  end)
  if not ok then
    savedProfile = previous
    error(result)
  end
  return true, result
end
store.settle_battle = function(seqId, mutator)
  local key = tostring(seqId)
  if savedProfile.processed_battles[key] then return false end
  local previous = clone(savedProfile)
  local ok, err = pcall(function()
    mutator(savedProfile)
    savedProfile.processed_battles[key] = {settled_at = 1}
    store.save(savedProfile)
  end)
  if not ok then
    savedProfile = previous
    error(err)
  end
  return true
end

TableData = {}
function TableData.GetConfig(id, tableName)
  if tableName == "BaseStage" and id == 50110102 then
    return {
      id = 50110102,
      chapter_id = 50000101,
      chapter_type = 1,
      next = {50110103},
      first_reward = {"1:21000001:200", "1:21000005:5", "1:21010001:500", "1:21000003:1000"},
      cost = {"1:21000004:5"},
    }
  elseif tableName == "BaseStage" and id == 50110103 then
    return {
      id = 50110103, chapter_id = 50000101, chapter_type = 1, type = 3,
      next = {50110104}, story_id = 10103, cost = {"1:21000004:5"},
      first_reward = {"1:21000001:200", "1:21000005:5", "1:21010001:500", "1:21000003:1000"},
    }
  elseif tableName == "BaseStage" and id == 50110310 then
    return {
      id = 50110310, chapter_id = 50000103, chapter_type = 1, type = 3,
      story_id = 10304, cost = {"1:21000004:15"},
      first_reward = {"1:21000001:200", "1:21000005:15", "1:21010001:700", "1:21000003:1400"},
    }
  elseif tableName == "BaseChapter" and id == 50000103 then
    return {id = 50000103, type = 1, next = 50000104, chapter_reward_stage = 50110310}
  elseif tableName == "BaseChapter" and id == 50000104 then
    return {id = 50000104, type = 1, pre = 50000103, stages = {50110401}}
  elseif tableName == "BasePlotReward" and id == 1040603007 then
    return {id = 1040603007, reward = {"1:21150001:1"}}
  elseif tableName == "BaseCard" then
    return {fashion_id = 12002271}
  elseif tableName == "BasePlayerLevelUp" then
    return {next_exp = 3, max_energy = 100}
  end
end

CardData = {}
function CardData.CalculatorCardAttr(_card, _params)
  return {[40000102] = 123456}
end

ActorData = {}
function ActorData.SaveActorData(data) ActorData.actor = clone(data) end
function ActorData.UpdateActorInfo(data)
  ActorData.updated = true
  ActorData.SaveActorData(data)
end
function ActorData.SaveItemData(data) ActorData.items = clone(data.items) end
WindowMsgEnum = {Common = {E_MSG_ITEM_CHANGE = "item-change", E_MSG_ACTOR_INFO_CHANGE = "actor-change", E_MSG_UPDATE_FUNC_ENTER = "update-feature"}}
UIMgr = {events = {}}
function UIMgr:SendBroadcastMessage(message)
  table.insert(self.events, message)
end

local fixture = {
  initData = {
    seqId = 0,
    stageId = 50110102,
    sceneType = 1,
    quickBattle = false,
    limitFrame = 5400,
    randomSeeds = {1, 2, 3},
    actorLeft = {
      uin = 1,
      leaderCardId = 10000227,
      burstOrderSetting = {},
      unitList = {
        {
          uid = 100001,
          id = 10000227,
          level = 340,
          quality = 4,
          grade = 5,
          pos = 101,
          skill2Level = {[41011227] = 4, [41012227] = 6},
          badgeSuitIds = {},
          badgeAttributes = {},
        }
      }
    },
    actorRight = {unitList = {}},
    neutral = {unitList = {}},
    buffs = {},
  },
  expected = {win = true, totalFrame = 186},
}
package.preload["OfflineBattleFixture"] = function() return fixture end

local battle = require("OfflineBattle").new(store)

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

local function itemCount(itemId)
  for _, item in ipairs(savedProfile.items) do
    if item.itemId == itemId then return item.count end
  end
  return 0
end

battle.initialize_profile()
assertEqual(#savedProfile.cardList, 1, "default card generated")
assertEqual(savedProfile.cardList[1].cardUid, 100001, "card uid")
assertEqual(savedProfile.cardList[1].skill2Level[41012227], 6, "card skills")
assertEqual(savedProfile.cardList[1].fashionId, 12002271, "base card fashion")
savedProfile.cardList[1].fashionId = 0
battle.initialize_profile()
assertEqual(savedProfile.cardList[1].fashionId, 12002271, "existing card fashion migrated")
assertEqual(savedProfile.sceneInfos[1].currentChapter, 50000101, "real chapter id")
assertEqual(savedProfile.sceneInfos[1].currentStageOpen, true, "stage open")
assertEqual(savedProfile.prepare[10000].sceneType, 1, "common prepare keeps real scene")

local prepareRequest = {stageId = 50110102, sceneType = 1, prepareStoreSceneType = 10000}
local firstPrepare = battle.handlers.PrepareBattleReq(prepareRequest, {sequence = 50})
assertEqual(firstPrepare.initData.seqId, 1, "first seqId")
assertEqual(firstPrepare.initData.actorLeft.uin, 10001, "profile uin")
assertEqual(firstPrepare.initData.actorLeft.unitList[1].uin, 10001, "unit uin")
assertEqual(firstPrepare.initData.actorLeft.unitList[1].hp, 123456, "positive hp")
assertEqual(firstPrepare.initData.actorLeft.unitList[1].maxHp, 123456, "positive max hp")
assertEqual(firstPrepare.initData.actorLeft.unitList[1].skill2Level, nil, "wire uses skillLevels")
assertEqual(#firstPrepare.initData.actorLeft.unitList[1].skillLevels, 2, "skillLevels array")
assertEqual(firstPrepare.initData.randomSeeds[3], 3, "random seeds preserved")
local prepareRetry = battle.handlers.PrepareBattleReq(prepareRequest, {sequence = 50})
assertEqual(prepareRetry.initData.seqId, 1, "prepare retry is idempotent")
assertEqual(savedProfile.nextBattleSeqId, 2, "retry does not allocate")
local secondPrepare = battle.handlers.PrepareBattleReq(prepareRequest, {sequence = 51})
assertEqual(secondPrepare.initData.seqId, 2, "new prepare allocates")
assertEqual(savedProfile.nextBattleSeqId, 3, "seq allocation persisted")

savedProfile.selfDetail = {currentStage = 50110102, winCount = 7, killMobCount = 9}
local request = {
  seqId = 1,
  stageId = 50110102,
  sceneType = 1,
  win = true,
  abort = false,
  costTime = 7,
  battleData = {initData = firstPrepare.initData, totalFrame = 186, killMobCount = 3},
}
local first = battle.handlers.ChallengeStageReq(request)
assertEqual(first.firstPass, true, "first pass")
assertEqual(first.FirstItemDrops[1].count, 200, "first reward")
assertEqual(first.info.challengeCount, 1, "challenge count")
assertEqual(first.battleData.totalFrame, 186, "official battle data")
assertEqual(first.level, 2, "actor level up")
assertEqual(first.exp, 2, "remaining actor exp")
assertEqual(itemCount(21000001), 200, "currency persisted")
assertEqual(itemCount(21000004), 90, "two prepare charges, no challenge charge")
assertEqual(itemCount(21000005), 0, "actor exp is not bag item")
assertEqual(savedProfile.actor.exp, 2, "actor exp persisted")
assertEqual(savedProfile.actor.level, 2, "actor level persisted")
assertEqual(savedProfile.itemsDirty, true, "item changes prevent archived stamina replay")
assertEqual(savedProfile.sceneInfos[1].currentStage, 50110103, "next stage unlocked")
assertEqual(savedProfile.sceneInfos[1].curChapterInfo.stageOpenProgress, 50110103, "chapter open progress persisted")
assertEqual(savedProfile.sceneInfos[1].curChapterInfo.stages[2].stageId, 50110102, "chapter records first clear")
assertEqual(savedProfile.sceneInfos[1].curChapterInfo.stages[2].hpPercent, 10000, "chapter clear health persisted")
assertEqual(savedProfile.chapters[50000101].stageOpenProgress, 50110103, "chapter snapshot persisted separately")
assertEqual(savedProfile.chapterDirty, true, "changed chapter prevents archive replay")
assertEqual(savedProfile.selfDetail.currentStage, 50110103, "detail follows current progress")
assertEqual(savedProfile.selfDetail.winCount, 8, "real archived wins increment once")
assertEqual(savedProfile.selfDetail.killMobCount, 12, "client kill count is added to real archived count")
assertEqual(savedProfile.sceneInfos[1].totalPassed, 2, "first success increments once")
assertEqual(savedProfile.sceneInfos[2].sceneType, 2, "battle must preserve other scenes")
assertEqual(savedProfile.sceneInfos[2].currentChapter, 50000202, "tower progress preserved")
assertEqual(ActorData.actor.level, 2, "client actor cache updated")
assertEqual(ActorData.updated, true, "actor info change notification")
assertEqual(ActorData.items[1].count, 90, "client item cache updated")
assertEqual(UIMgr.events[#UIMgr.events], "item-change", "item change broadcast")

local duplicate = battle.handlers.ChallengeStageReq(request)
assertEqual(duplicate.firstPass, true, "duplicate returns original response")
assertEqual(itemCount(21000001), 200, "duplicate does not reward twice")
assertEqual(itemCount(21000004), 90, "duplicate does not consume stamina")
assertEqual(savedProfile.selfDetail.winCount, 8, "duplicate does not increment wins")
assertEqual(savedProfile.selfDetail.killMobCount, 12, "duplicate does not increment kills")

local second = battle.handlers.ChallengeStageReq({
  seqId = 2,
  stageId = 50110102,
  sceneType = 1,
  win = true,
  battleData = {initData = secondPrepare.initData, totalFrame = 180},
})
assertEqual(second.firstPass, false, "second battle is not first pass")
assertEqual(#second.FirstItemDrops, 0, "no first reward next time")
assertEqual(second.info.challengeCount, 2, "second challenge count")
assertEqual(itemCount(21000004), 90, "challenge does not consume stamina again")
assertEqual(savedProfile.sceneInfos[1].totalPassed, 2, "repeat win does not increment totalPassed")

local prepareInfo = battle.handlers.GetStagePrepareInfoReq({sceneType = 1, stageId = 50110102, prepareStoreSceneType = 10000})
assertEqual(prepareInfo.info.cardUid2Pos[100001], 101, "default formation")
local currentPrepare = battle.handlers.GetStagePrepareInfoReq({sceneType = 1, stageId = 50110307, prepareStoreSceneType = 10000})
assertEqual(currentPrepare.info.stageId, 50110307, "prepare response follows requested stage instead of stale metadata")
assertEqual(currentPrepare.info.sceneType, 1, "prepare response follows requested scene type")
battle.handlers.SaveStagePrepareInfoReq({
  prepareStoreSceneType = 10000,
  cardUid2Pos = {[100001] = 202},
  buildUid2Pos = {},
  leaderCardId = 10000227,
  burstOrderSetting = {},
})
local saved = battle.handlers.GetStagePrepareInfoReq({sceneType = 1, stageId = 50110102, prepareStoreSceneType = 10000})
assertEqual(saved.info.cardUid2Pos[100001], 202, "formation persisted")
assertEqual(saved.info.sceneType, 1, "storage type is not battle scene")
assertEqual(battle.handlers.GetSceneInfoReq({sceneTypes = {1}}).sceneInfos[1].currentChapter, 50000101, "scene chapter")

savedProfile.stageInfos = {}
savedProfile.passedStages = {}
savedProfile.battleResults = {}
savedProfile.processed_battles = {}
savedProfile.sceneInfos[1].totalPassed = 1
savedProfile.sceneInfos[1].currentStage = 50110102
savedProfile.items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0}}
local lost = battle.handlers.ChallengeStageReq({
  seqId = 100, stageId = 50110102, sceneType = 1, win = false,
  battleData = {initData = firstPrepare.initData, totalFrame = 10},
})
assertEqual(lost.firstPass, false, "loss is not first pass")
local wonAfterLoss = battle.handlers.ChallengeStageReq({
  seqId = 101, stageId = 50110102, sceneType = 1, win = true,
  battleData = {initData = firstPrepare.initData, totalFrame = 186},
})
assertEqual(wonAfterLoss.firstPass, true, "win after loss keeps first pass")
assertEqual(savedProfile.sceneInfos[1].totalPassed, 2, "only first success counts")
savedProfile.stageInfos = {}
savedProfile.passedStages = {}
savedProfile.battleResults = {}
savedProfile.processed_battles = {}
savedProfile.sceneInfos[1].totalPassed = 1
savedProfile.sceneInfos[1].currentStage = 50110102
savedProfile.items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0}}
local aborted = battle.handlers.ChallengeStageReq({
  seqId = 102, stageId = 50110102, sceneType = 1, win = true, abort = true,
  battleData = {initData = firstPrepare.initData, totalFrame = 10},
})
assertEqual(aborted.firstPass, false, "abort is not first pass")
local wonAfterAbort = battle.handlers.ChallengeStageReq({
  seqId = 103, stageId = 50110102, sceneType = 1, win = true,
  battleData = {initData = firstPrepare.initData, totalFrame = 186},
})
assertEqual(wonAfterAbort.firstPass, true, "win after abort keeps first pass")
assertEqual(savedProfile.sceneInfos[1].totalPassed, 2, "abort and repeat do not increment")

savedProfile.items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 0, expireStamp = 0}}
local nextBeforeRejected = savedProfile.nextBattleSeqId
local prepareOk = pcall(battle.handlers.PrepareBattleReq, prepareRequest, {sequence = 99})
assertEqual(prepareOk, false, "zero stamina prepare rejected")
assertEqual(savedProfile.nextBattleSeqId, nextBeforeRejected, "rejected prepare does not allocate")

savedProfile.items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0}}
savedProfile.stageInfos = {["50110102"] = {hpPercent = 10000}}
savedProfile.passedStages = nil
battle.initialize_profile()
assertEqual(savedProfile.passedStages["50110102"], true, "legacy win migrates to passedStages")

savedProfile.sceneInfos[1].currentChapter = 50000103
savedProfile.sceneInfos[1].currentStage = 50110307
savedProfile.sceneInfos[1].curChapterInfo = {chapterId = 50000103, stages = {}, stageOpenProgress = 50110307}
battle.initialize_profile()
assertEqual(savedProfile.sceneInfos[1].currentChapter, 50000103, "archive chapter must not be reset")
assertEqual(savedProfile.sceneInfos[1].currentStage, 50110307, "archive stage must not be reset")
assertEqual(savedProfile.sceneInfos[1].curChapterInfo.chapterId, 50000103, "archive chapter detail preserved")

savedProfile.stageInfos = {}
savedProfile.passedStages = {}
savedProfile.battleResults = {}
savedProfile.processed_battles = {}
local archivedPast = battle.handlers.ChallengeStageReq({
  seqId = 200, stageId = 50110102, sceneType = 1, win = true,
  battleData = {initData = firstPrepare.initData, totalFrame = 186},
})
assertEqual(archivedPast.firstPass, false, "real mainline progress prevents duplicate first rewards")
assertEqual(#archivedPast.FirstItemDrops, 0, "past archived stage grants no first reward")
assertEqual(savedProfile.sceneInfos[1].currentChapter, 50000103, "past stage cannot regress real chapter")
assertEqual(savedProfile.sceneInfos[1].currentStage, 50110307, "past stage cannot regress real stage")

savedProfile.stageInfos = {}
savedProfile.passedStages = {}
savedProfile.battleResults = {}
savedProfile.processed_battles = {}
savedProfile.processed_transactions = {}
savedProfile.selfDetail = {currentStage = 50110103, winCount = 0, killMobCount = 0}
savedProfile.sceneInfos[1].currentChapter = 50000101
savedProfile.sceneInfos[1].currentStage = 50110103
savedProfile.sceneInfos[1].curChapterInfo = {chapterId = 50000101, stages = {}, stageOpenProgress = 50110103}
savedProfile.sceneInfos[1].totalPassed = 2
savedProfile.items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0}}
savedProfile.plotIdLst = {10101}
savedProfile.transactionSession = 7
local plotRequest = {stageId = 50110103, sceneType = 1, win = true}
local plot = battle.handlers.ChallengeStageReq(plotRequest)
assertEqual(plot.firstPass, true, "plot first pass without seqId or battleData")
assertEqual(plot.battleData, nil, "plot does not invent combat data")
assertEqual(#plot.FirstItemDrops, 4, "plot grants configured first rewards")
assertEqual(itemCount(21000004), 95, "plot consumes configured stamina once")
assertEqual(savedProfile.sceneInfos[1].currentStage, 50110104, "plot advances to next stage")
assertEqual(savedProfile.passedStages["50110103"], true, "plot passed stage persisted")
assertEqual(savedProfile.processed_transactions["plot:1:50110103"] ~= nil, true, "plot has a durable transaction")
local plotReplay = battle.handlers.ChallengeStageReq(plotRequest)
assertEqual(plotReplay.firstPass, true, "plot replay returns original result")
assertEqual(itemCount(21000004), 95, "plot replay does not consume stamina")
assertEqual(itemCount(21000001), 200, "plot replay does not grant currency")
assertEqual(savedProfile.stageInfos["50110103"].challengeCount, 1, "plot replay does not increment count")
assertEqual(savedProfile.selfDetail.killMobCount, 0, "plot never invents kills")

local finished = battle.handlers.FinishPlotReq({plotId = 10304}, {sequence = 88})
assertEqual(finished.plotId, 10304, "finished plot id")
assertEqual(finished.skip, false, "ordinary plot completion is not skip")
assertEqual(#finished.rewards, 0, "10304 has no BasePlotReward entry")
assertEqual(savedProfile.plotIdLst[2], 10304, "finished plot persisted")
assertEqual(savedProfile.plotsDirty, true, "finished plot prevents archived list replay")
local finishedReplay = battle.handlers.FinishPlotReq({plotId = 10304}, {sequence = 88})
assertEqual(#finishedReplay.rewards, 0, "plot completion replay has no new rewards")
assertEqual(#savedProfile.plotIdLst, 2, "finished plot replay does not duplicate ids")
local rewardDialog = battle.handlers.FinishPlotReq({stepIds = {1040603007}, skip = true}, {sequence = 89})
assertEqual(rewardDialog.rewards[1].itemId, 21150001, "BasePlotReward grants configured item")
assertEqual(rewardDialog.rewards[1].count, 1, "BasePlotReward count")
assertEqual(rewardDialog.skip, true, "skip flag preserved")
assertEqual(savedProfile.plotRewardSteps["1040603007"], true, "reward dialog persisted")
assertEqual(itemCount(21150001), 1, "reward dialog item persisted")
battle.handlers.FinishPlotReq({stepIds = {1040603007}, skip = true}, {sequence = 89})
assertEqual(itemCount(21150001), 1, "same reward dialog replay does not grant twice")
savedProfile.transactionSession = 8
local newSessionReward = battle.handlers.FinishPlotReq({stepIds = {1040603007}, skip = true}, {sequence = 1})
assertEqual(#newSessionReward.rewards, 0, "new session does not replay old reward dialog")
assertEqual(itemCount(21150001), 1, "new session old reward count unchanged")

savedProfile.sceneInfos[1].currentChapter = 50000103
savedProfile.sceneInfos[1].currentStage = 50110310
savedProfile.sceneInfos[1].curChapterInfo = {chapterId = 50000103, stages = {}, stageOpenProgress = 50110310}
savedProfile.sceneInfos[1].totalPassed = 9
savedProfile.items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0}}
local chapterEnd = battle.handlers.ChallengeStageReq({stageId = 50110310, sceneType = 1, win = true})
assertEqual(chapterEnd.firstPass, true, "chapter-end plot first pass")
assertEqual(chapterEnd.currentChapter, 50000104, "chapter-end response unlocks configured next chapter")
assertEqual(savedProfile.sceneInfos[1].currentChapter, 50000104, "chapter-end unlocks configured next chapter")
assertEqual(savedProfile.sceneInfos[1].currentStage, 50110401, "chapter-end opens first stage of next chapter")
assertEqual(savedProfile.sceneInfos[1].curChapterInfo.stageOpenProgress, 50110401, "next chapter has its own open progress")
assertEqual(savedProfile.sceneInfos[1].totalPassed, 0, "next chapter starts with zero passed stages")
assertEqual(savedProfile.chapters[50000103].stages[1].stageId, 50110310, "completed chapter keeps its completed stage")
assertEqual(savedProfile.chapters[50000104].stageOpenProgress, 50110401, "next chapter snapshot is persisted")
assertEqual(itemCount(21000004), 85, "chapter-end consumes configured stamina")
savedProfile.sceneInfos[1].currentChapter = 50000103
savedProfile.sceneInfos[1].currentStage = 0
savedProfile.selfDetail.currentStage = 0
battle.initialize_profile()
assertEqual(savedProfile.sceneInfos[1].currentChapter, 50000104, "legacy completed chapter migrates to next chapter")
assertEqual(savedProfile.sceneInfos[1].currentStage, 50110401, "legacy completion opens next chapter first stage")
assertEqual(savedProfile.selfDetail.currentStage, 50110401, "legacy detail follows next chapter")
assertEqual(savedProfile.chapters[50000103].stages[1].stageId, 50110310, "migration preserves completed chapter record")

savedProfile.sceneInfos[1].currentChapter = 50000101
savedProfile.sceneInfos[1].currentStage = 50110103
savedProfile.stageInfos = {}
savedProfile.passedStages = {}
savedProfile.battleResults = {}
savedProfile.processed_transactions = {}
savedProfile.items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 0, expireStamp = 0}}
local plotOk, plotError = pcall(battle.handlers.ChallengeStageReq, plotRequest)
assertEqual(plotOk, false, "plot rejects insufficient stamina")
assertEqual(tostring(plotError):find("材料不足", 1, true) ~= nil, true, "plot insufficient stamina is explicit")
assertEqual(savedProfile.sceneInfos[1].currentStage, 50110103, "failed plot does not advance")
assertEqual(itemCount(21000001), 0, "failed plot grants no currency")

print("OFFLINE_BATTLE_LUA_OK")
