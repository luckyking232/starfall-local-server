local root = arg[1]
local game = arg[2]
local runtime = arg[3]
package.path = runtime .. "/?.lua;" .. game .. "/?.lua;" .. root .. "/patches/lua/?.lua;" .. package.path
IsBattleServer = true
IsBattleTest = false
DataFromeGameServer = nil
MessageSendToGameServer = nil
local hostPrint = print
require("Util")
print = hostPrint
printError = hostPrint
printWarning = hostPrint
require("GlobalConst")
Proto = require("Proto")
TableData = require("TableData")
require("headless_compat").patch_table_data(TableData)
MathUtil = require("MathUtil")
NumberUtil = require("NumberUtil")
StringUtil = require("StringUtil")
require("ActorScriptList")
require("CardScriptList")
require("BattleScriptList")

local broadcasts = {}
UIMgr = {SendBroadcastMessage = function(_self, message) table.insert(broadcasts, message) end}
WindowMsgEnum = {Common = {E_MSG_ITEM_CHANGE = "item-change"}}
ActorData = ActorData or {}
ActorData.UpdateActorInfo = function(data) ActorData.lastActor = data end
ActorData.SaveItemData = function(data) ActorData.lastItems = data.items end
local solverControl = require("solver_control")

local function clone(value, seen)
  if type(value) ~= "table" then return value end
  seen = seen or {}
  if seen[value] then return seen[value] end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do result[clone(key, seen)] = clone(item, seen) end
  return result
end
local function equal(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
  end
end
local function equalTable(actual, expected, path)
  equal(type(actual), "table", path)
  for key, value in pairs(expected) do
    local field = path .. "[" .. tostring(key) .. "]"
    if type(value) == "table" then
      equalTable(actual[key], value, field)
    else
      equal(actual[key], value, field)
    end
  end
  for key in pairs(actual) do
    equal(expected[key] ~= nil, true, path .. " contains unexpected key " .. tostring(key))
  end
end
local function truth(value, message)
  if not value then error(message or "expected a value", 2) end
end
local function rejected(callback, message)
  local ok, err = pcall(callback)
  equal(ok, false, message or "operation must be rejected")
  return tostring(err)
end
local function newStore(profile)
  local saved = clone(profile)
  local revision = 0
  local store = {}
  store.load = function() return clone(saved) end
  store.save = function(next) saved = clone(next) revision = revision + 1 return revision end
  store.revision = function() return revision end
  store.settle_once = function(key, mutator)
    key = tostring(key)
    saved.processed_transactions = saved.processed_transactions or {}
    local receipt = saved.processed_transactions[key]
    if receipt then return false, clone(receipt.result) end
    local previous = clone(saved)
    local ok, result = pcall(function()
      local value = mutator(saved)
      saved.processed_transactions[key] = {settled_at = 1, result = clone(value)}
      store.save(saved)
      return value
    end)
    if not ok then saved = previous error(result) end
    return true, result
  end
  store.settle_battle = function(seqId, mutator)
    local key = tostring(seqId)
    if saved.processed_battles[key] then return false end
    local previous = clone(saved)
    local ok, err = pcall(function()
      mutator(saved)
      saved.processed_battles[key] = {settled_at = 1}
      store.save(saved)
    end)
    if not ok then saved = previous error(err) end
    return true
  end
  store.peek = function() return saved end
  store.mutate = function(fn) fn(saved) end
  return store
end
local function realCard(uid, cardId, level)
  local config = assert(TableData.GetConfig(cardId, "BaseCard"))
  local skill2Level = {}
  for _, key in ipairs({"normal_skill", "special_skill", "burst_skill"}) do
    local skillId = config[key]
    if type(skillId) == "number" and skillId > 0 then skill2Level[skillId] = 1 end
  end
  return {
    cardUid = uid, uin = 10001, cardId = cardId, level = level or 71, quality = 2, grade = 5,
    exp = 0, power = 0, skill2Level = skill2Level, gradeUpSkills = {}, attributes = {},
    fashionId = config.fashion_id, ownFashionIds = {}, wearBadgeUids = {}, badgeSuitIds = {},
    badgeAttributes = {}, badgeId2Levels = {}, focus = false, handBookReward = false,
  }
end
local function baseProfile()
  local cards = {}
  local ids = {10000119, 10000143, 10000104, 10000140, 10000106, 10000155, 10000117, 10000126}
  for index, cardId in ipairs(ids) do cards[index] = realCard(88100 + index, cardId) end
  return {
    actor = {uin = 10001, name = "霜冻测试", level = 21, exp = 210},
    items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0}},
    nextItemUid = 100000, cardList = cards, badges = {}, teams = {},
    sceneInfos = {{sceneType = 1, currentChapter = 50000104, currentStage = 50110401, totalPassed = 2}},
    nextBattleSeqId = 1, processed_battles = {}, battleResults = {},
    manorExploration = {localSimulation = true, reconstructed = true},
  }
end
local function count(profile, itemId)
  local total = 0
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then total = total + item.count end
  end
  return total
end
local function formation()
  return {
    [88101] = 104, [88102] = 202, [88103] = 204, [88104] = 206,
    [88105] = 301, [88106] = 306, [88107] = 501, [88108] = 503,
  }
end
local function makeBattle(store)
  local battle = require("OfflineBattle").new(store)
  battle.initialize_profile()
  local frost = require("OfflineFrost").new(store, 1)
  frost.initialize_profile()
  battle.frost = frost
  return battle, frost
end
local function prepare(battle, sequence)
  return battle.handlers.PrepareBattleReq({
    stageId = 50190001, sceneType = 8, prepareStoreSceneType = 10000,
    cardUid2Pos = formation(), leaderCardId = 10000119,
  }, {sequence = sequence})
end
local function runRealBattle(initData)
  MessageSendToGameServer = nil
  solverControl.install({mode = "auto"})
  BattleMgr.isTestBalance = true
  BattleMgr.InitBattle({initData = clone(initData)}, true, false)
  local result = MessageSendToGameServer
  MessageSendToGameServer = nil
  if BattleScene and BattleScene.Clear then BattleScene.Clear() end
  assert(result, "真实霜冻战斗没有产生结算")
  return result
end
local function syntheticBattle(seqId, win, score, layers)
  return {
    seqId = seqId, stageId = 50190001, sceneType = 8, win = win,
    battleData = {killMobCount = 0, totalFrame = 100, challengeResultData = {
      score = score, buffList = {[46600001] = layers},
    }},
  }
end

local store = newStore(baseProfile())
store.mutate(function(profile)
  local stages, openStages = {}, {}
  for _, stageId in ipairs(TableData.GetConfig(50004001, "BaseChapter").stages) do
    table.insert(stages, {stageId = stageId, buffLayer = 0, targets = {}, openStamp = 0, score = 0, isUnLock = true})
    table.insert(openStages, stageId)
  end
  profile.manorExploration.frostInfo = {
    localSimulation = true, chapterId = 50004001, endStamp = os.time() + 100,
    stages = stages, openStages = openStages, highScore = {}, buffList = {}, chapterTarget = 0,
  }
  local mainline = assert(TableData.GetConfig(50110307, "BaseStage"))
  local stageInfo = {stageId = mainline.id, sceneType = mainline.chapter_type,
    chapterId = mainline.chapter_id, hpPercent = 10000}
  local chapterInfo = {chapterId = mainline.chapter_id, stages = {stageInfo}, stageOpenProgress = 0}
  profile.stageInfos = {[tostring(mainline.id)] = stageInfo}
  profile.passedStages = {[mainline.id] = true}
  profile.chapters = {[mainline.chapter_id] = chapterInfo}
end)
local battle, frost = makeBattle(store)
local initial = frost.handlers.BuffStageGetInfoReq({})
equal(initial.chapterId, 50004001, "real frost chapter")
equal(#initial.stages, 5, "all configured stages are returned")
equal(#initial.openStages, 1, "only the first stage is initially open")
equal(initial.openStages[1], 50190001, "real first stage")
equal(initial.stages[1].isUnLock, true, "first stage is unlocked")
equal(initial.stages[2].isUnLock, false, "unearned second stage is not falsely unlocked")
equal(initial.stages[1].targets[1001], 0, "no fabricated completion")
local originalData = require("FrostDungeonData")
originalData.SetFrostDungeonInfo(initial)
equal(originalData.GetLevelChallenges(50190001)[1].state, 0, "original target parser accepts initial state")

local prepared = prepare(battle, 50)
equal(prepared.initData.sceneType, 8, "frost scene type")
equal(prepared.initData.actorRight.monsterGroupId, 50283001, "real summon group")
equal(prepared.initData.mapId, 10807, "real frost map")
equal(prepared.initData.buffs[1].key, 46600001, "real detonation buff")
equal(prepared.initData.buffs[1].value, 0, "first stage starts without inherited layers")
local actual = runRealBattle(prepared.initData)
equal(actual.win, true, "real formation survives the actual first frost battle")
truth(actual.battleData.challengeResultData, "real battle uploads score and buffs")
local score = actual.battleData.challengeResultData.score
local layers = actual.battleData.challengeResultData.buffList[46600001] or 0
truth(score >= 0, "real score is nonnegative")
local mainline = clone(store.peek().sceneInfos)
local actorExp = store.peek().actor.exp
local challenge = battle.handlers.ChallengeStageReq(actual)
equal(challenge.win, true, "frost challenge preserves actual victory")
equal(challenge.firstPass, false, "frost is not a mainline first pass")
equal(challenge.battleData.challengeResultData.score, score, "original score is returned")
equal(frost.handlers.BuffStageGetInfoReq({}).stages[1].score, score, "score is persisted")
equal(frost.handlers.BuffStageGetInfoReq({}).highScore[50190001], score, "high score is persisted")
equal(frost.handlers.BuffStageGetInfoReq({}).stages[1].buffLayer, layers, "actual buff layer is persisted")
equal(frost.handlers.BuffStageGetInfoReq({}).stages[1].targets[1001], 1, "winning completes first target")
equal(store.peek().stageInfos["50190001"].challengeCount, 1, "frost challenge counted once")
equal(store.peek().passedStages["50190001"], nil, "frost victory leaves the general pass index alone")
equal(store.peek().sceneInfos[1].currentStage, mainline[1].currentStage, "mainline stage is unchanged")
equal(#store.peek().sceneInfos, #mainline, "no mainline scene is created for frost")
equal(store.peek().actor.exp, actorExp, "frost does not grant actor experience")
equal(store.peek().actor.level, 21, "frost does not change actor level")
local revision = store.revision()
local replay = battle.handlers.ChallengeStageReq(actual)
equal(replay.battleData.totalFrame, challenge.battleData.totalFrame, "replay returns original battle")
equal(store.peek().stageInfos["50190001"].challengeCount, 1, "replay cannot double challenge count")
equal(store.revision(), revision, "battle replay does not write again")

local reward = frost.handlers.BuffStageRewardReq({rewardStage = 50190001, rewardId = 1001}, {sequence = 51})
equal(reward.rewards[1].item.itemId, 21000001, "first target opal")
equal(reward.rewards[1].item.count, 20, "first target opal count")
equal(reward.rewards[2].item.itemId, 21010103, "first target upgrade item")
equal(reward.rewards[3].item.count, 15000, "first target gold count")
equal(reward.stage.targets[1001], 2, "claimed target is rewarded")
equal(count(store.peek(), 21000001), 20, "opal is actually granted")
equal(count(store.peek(), 21000003), 15000, "gold is actually granted")
revision = store.revision()
local rewardReplay = frost.handlers.BuffStageRewardReq({rewardStage = 50190001, rewardId = 1001}, {sequence = 51})
equal(rewardReplay.stage.targets[1001], 2, "reward replay preserves state")
equal(store.revision(), revision, "reward replay does not write again")
equal(count(store.peek(), 21000001), 20, "reward replay cannot duplicate opal")
local restarted = require("OfflineFrost").new(store, 1)
restarted.handlers.BuffStageRewardReq({rewardStage = 50190001, rewardId = 1001}, {sequence = 51})
equal(store.revision(), revision, "restarted reward replay is idempotent")
rejected(function()
  restarted.handlers.BuffStageRewardReq({rewardStage = 50190001, rewardId = 1001}, {sequence = 52})
end, "already claimed target is rejected")
rejected(function()
  restarted.handlers.BuffStageRewardReq({rewardStage = 50190001, rewardId = 9999}, {sequence = 53})
end, "unknown target is rejected")
rejected(function()
  restarted.handlers.BuffStageRewardReq({rewardStage = 0, rewardId = 1201}, {sequence = 54})
end, "chapter reward cannot be claimed with incomplete stages")

for _, legacy in ipairs({false, true}) do
  local label = legacy and "legacy frost index" or "fresh frost restart"
  local before = store.load()
  if legacy then
    before.passedStages[50190001] = true
    before.passedStages["50190001"] = true
    local stageInfo = before.stageInfos["50190001"]
    stageInfo.sceneType = nil
    before.stageInfos[50190001] = stageInfo
    before.stageInfos["50190001"] = nil
    before.stageInfos[50120101] = {hpPercent = 10000}
  end
  local restartStore = newStore(before)
  local restartedBattle, restartedFrost = makeBattle(restartStore)
  local after = restartStore.peek()
  equal(after.passedStages["50190001"], nil, label .. " string key")
  equal(after.passedStages[50190001], nil, label .. " numeric key")
  equal(after.passedStages["50110307"], true, "real mainline string index survives restart")
  equal(after.passedStages[50110307], true, "real mainline numeric index survives restart")
  if legacy then
    equal(after.passedStages["50120101"], true, "legacy tower victory still migrates")
  end
  equalTable(after.stageInfos, before.stageInfos, "stage records")
  equalTable(after.sceneInfos, before.sceneInfos, "scene progress")
  equalTable(after.chapters, before.chapters, "chapter progress")
  equalTable(after.manorExploration.frostInfo, before.manorExploration.frostInfo, "frost progress")
  equalTable(after.processed_battles, before.processed_battles, "battle settlement markers")
  equalTable(after.battleResults, before.battleResults, "battle receipts")
  equalTable(after.processed_transactions, before.processed_transactions, "reward receipts")
  equalTable(after.items, before.items, "claimed rewards")
  local restartedRevision = restartStore.revision()
  equalTable(restartedBattle.handlers.ChallengeStageReq(actual), challenge, "battle replay after restart")
  local restartedReward = restartedFrost.handlers.BuffStageRewardReq(
    {rewardStage = 50190001, rewardId = 1001}, {sequence = 51})
  equalTable(restartedReward, reward, "reward replay after restart")
  equal(restartStore.revision(), restartedRevision, "replays after restart do not write again")
  local settled = restartStore.load()
  makeBattle(restartStore)
  equalTable(restartStore.peek(), settled, "repeated initialization")
end

local boundaryStore = newStore(baseProfile())
local boundaryBattle, boundary = makeBattle(boundaryStore)
prepare(boundaryBattle, 60)
boundaryBattle.handlers.ChallengeStageReq(syntheticBattle(1, true, 4999, 17))
local mid = boundary.handlers.BuffStageGetInfoReq({})
equal(mid.stages[1].targets[1101], 1, "3000 target is complete")
equal(mid.stages[1].targets[1102], 1, "4000 target is complete")
equal(mid.stages[1].targets[1103], 0, "5000 target is not complete at 4999")
equal(mid.stages[1].buffLayer, 17, "actual layer is stored")
equal(mid.openStages[2], 50190002, "real pre and buff requirement opens the next stage")
prepare(boundaryBattle, 61)
boundaryBattle.handlers.ChallengeStageReq(syntheticBattle(2, true, 5000, 18))
local full = boundary.handlers.BuffStageGetInfoReq({})
equal(full.stages[1].targets[1103], 1, "5000 target is complete at 5000")
equal(full.highScore[50190001], 5000, "highest score is preserved")
equal(full.stages[1].buffLayer, 18, "best achieved layer is preserved")
local chapterTarget = boundary.handlers.BuffStageRewardReq({rewardStage = 50190001, rewardId = 1103}, {sequence = 62})
equal(chapterTarget.stage.targets[1103], 2, "5000 reward can be claimed")
rejected(function()
  boundary.handlers.BuffStageRewardReq({rewardStage = 50190001, rewardId = 1104}, {sequence = 63})
end, "a target from another stage is rejected")
boundaryStore.mutate(function(profile)
  for _, stage in ipairs(profile.manorExploration.frostInfo.stages) do
    stage.score = 3000
    profile.manorExploration.frostInfo.highScore[stage.stageId] = 3000
  end
end)
local chapterReady = boundary.handlers.BuffStageGetInfoReq({})
equal(chapterReady.chapterTarget, 1, "all real scores complete the chapter target")
local chapterReward = boundary.handlers.BuffStageRewardReq({rewardStage = 0, rewardId = 1201}, {sequence = 64})
equal(chapterReward.stage, nil, "chapter reward has no single stage")
equal(chapterReward.chapterTarget, 2, "chapter reward is recorded")
equal(chapterReward.rewards[1].item.count, 110, "chapter opal count")

local lossStore = newStore(baseProfile())
local lossBattle, loss = makeBattle(lossStore)
prepare(lossBattle, 70)
lossBattle.handlers.ChallengeStageReq(syntheticBattle(1, false, 9999, 99))
local failed = loss.handlers.BuffStageGetInfoReq({})
equal(failed.stages[1].targets[1001], 0, "loss does not complete the first target")
equal(failed.stages[1].targets[1103], 0, "loss does not complete score targets")
equal(failed.stages[1].buffLayer, 0, "loss does not grant buff layers")
equal(failed.highScore[50190001], nil, "loss does not set high score")
rejected(function()
  loss.handlers.BuffStageRewardReq({rewardStage = 50190001, rewardId = 1001}, {sequence = 71})
end, "loss cannot claim rewards")

print("OFFLINE_FROST_LUA_OK")
