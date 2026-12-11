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

local fixture = require("OfflineBattleFixture")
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

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
  end
end

local function assertTrue(value, message)
  if value ~= true then
    error((message or "assertion failed") .. ": expected true, got " .. tostring(value), 2)
  end
end

local function assertError(pattern, fn, message)
  local ok, err = pcall(fn)
  if ok then
    error((message or "assertion failed") .. ": expected error matching " .. pattern .. ", got success", 2)
  end
  if not tostring(err):match(pattern) then
    error((message or "assertion failed") .. ": error '" .. tostring(err) .. "' does not match " .. pattern, 2)
  end
end

local function newStore(profile)
  local saved = clone(profile)
  local store = {}
  store.load = function() return clone(saved) end
  store.save = function(next) saved = clone(next) return 1 end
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
    if not ok then
      saved = previous
      error(result)
    end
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
    if not ok then
      saved = previous
      error(err)
    end
    return true
  end
  store.peek = function() return saved end
  store.mutate = function(fn) fn(saved) end
  return store
end

local function baseProfile()
  return {
    actor = {uin = 10001, name = "单机玩家", level = 1, exp = 0},
    items = {{itemUid = 1, uin = 10001, itemId = 21000004, count = 100, expireStamp = 0}},
    nextItemUid = 100000,
    cardList = {}, badges = {}, teams = {},
    sceneInfos = {{
      sceneType = 1, currentChapter = 50000101, unlocked = true, inOpenTime = true,
      totalPassed = 1, currentStage = 50110102, currentStageOpen = true, rewardedChapter = 0,
    }},
    nextBattleSeqId = 1, processed_battles = {}, battleResults = {},
  }
end

local function realCard(uid, cardId, overrides)
  local config = TableData.GetConfig(cardId, "BaseCard")
  assert(config, "BaseCard 缺少配置：" .. tostring(cardId))
  local skill2Level = {}
  for _, key in ipairs({"normal_skill", "special_skill", "burst_skill"}) do
    local skillId = config[key]
    if type(skillId) == "number" and skillId > 0 then
      skill2Level[skillId] = 1
    end
  end
  local card = {
    cardUid = uid, uin = 10001, cardId = cardId,
    level = config.level, quality = config.quality, grade = config.grade,
    exp = 0, power = 0, skill2Level = skill2Level,
    gradeUpSkills = {}, attributes = {}, fashionId = config.fashion_id,
    ownFashionIds = {}, wearBadgeUids = {}, badgeSuitIds = {}, badgeAttributes = {},
    badgeId2Levels = {}, focus = false, handBookReward = false,
  }
  for key, value in pairs(overrides or {}) do
    card[key] = value
  end
  return card
end

local function itemCount(profile, itemId)
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then return item.count end
  end
  return 0
end

local function runRealBattle(initData)
  MessageSendToGameServer = nil
  solverControl.install({mode = "auto"})
  BattleMgr.isTestBalance = true
  BattleMgr.InitBattle({initData = clone(initData)}, true, false)
  local result = MessageSendToGameServer
  MessageSendToGameServer = nil
  if BattleScene and BattleScene.Clear then BattleScene.Clear() end
  assert(result, "真实战斗没有产生结算消息")
  return result
end

local function damageRow(result, uid)
  for _, row in ipairs(result.battleData.unitDamage or {}) do
    if row.uid == uid then return row end
  end
  return nil
end

local BIG_UID = 439976280859913461

-- ---------------------------------------------------------------------------
-- S1: 50110102 回归——通用路径必须复现真机金样
-- ---------------------------------------------------------------------------
do
  local store = newStore(baseProfile())
  local battle = require("OfflineBattle").new(store)
  battle.initialize_profile()
  local profile = store.peek()
  assertEqual(#profile.cardList, 1, "S1 默认卡数量")
  assertEqual(profile.cardList[1].cardUid, 100001, "S1 默认卡 uid")

  local prepare = battle.handlers.PrepareBattleReq(
    {stageId = 50110102, sceneType = 1, prepareStoreSceneType = 10000}, {sequence = 50})
  local initData = prepare.initData
  assertEqual(initData.seqId, 1, "S1 seqId")
  assertEqual(initData.stageId, 50110102, "S1 stageId")
  assertEqual(initData.sceneType, 1, "S1 sceneType 来自 chapter_type")
  assertEqual(initData.quickBattle, false, "S1 quickBattle")
  assertEqual(prepare.initMd5, "", "S1 initMd5")
  assertEqual(initData.limitFrame, 5400, "S1 limitFrame 离线策略值")
  assertEqual(#initData.randomSeeds, 4096, "S1 随机种子数量")
  assertEqual(initData.randomSeeds[1], fixture.initData.randomSeeds[1], "S1 种子可复现(首)")
  assertEqual(initData.randomSeeds[4096], fixture.initData.randomSeeds[4096], "S1 种子可复现(尾)")
  assertEqual(initData.actorLeft.uin, 10001, "S1 左阵营 uin")
  assertEqual(initData.actorLeft.leaderCardId, 10000227, "S1 队长")
  assertEqual(initData.actorLeft.burstOrderSetting[1].job, 5, "S1 总攻职业")
  assertEqual(initData.actorLeft.burstOrderSetting[1].cardList[1], 100001, "S1 总攻卡")
  assertEqual(#initData.actorLeft.unitList, 1, "S1 单卡")
  local unit = initData.actorLeft.unitList[1]
  assertEqual(unit.uid, 100001, "S1 单位 uid")
  assertEqual(unit.uin, 10001, "S1 单位 uin")
  assertEqual(unit.id, 10000227, "S1 单位卡 id")
  assertEqual(unit.pos, 101, "S1 站位")
  assertEqual(unit.level, 340, "S1 等级")
  assertEqual(unit.quality, 4, "S1 突破")
  assertEqual(unit.grade, 5, "S1 觉醒")
  assertEqual(unit.fashionId, 12002271, "S1 时装")
  assertEqual(unit.skill2Level, nil, "S1 线上格式无 skill2Level")
  assertEqual(#unit.skillLevels, 12, "S1 技能数量")
  for index = 2, #unit.skillLevels do
    assertTrue(unit.skillLevels[index].skillId > unit.skillLevels[index - 1].skillId, "S1 技能按 id 排序")
  end
  assertTrue(unit.hp > 0 and unit.hp == unit.maxHp, "S1 满血")
  assertEqual(type(unit.badgeSuitIds), "table", "S1 徽章套装字段")
  assertEqual(type(unit.badgeAttributes), "table", "S1 徽章属性字段")
  assertEqual(initData.actorRight.uin, 0, "S1 右阵营非玩家 uin=0")
  assertEqual(initData.actorRight.monsterGroupId, 50210101, "S1 怪物组来自 BaseStage")
  assertEqual(#initData.actorRight.unitList, 0, "S1 敌人由客户端配置生成")
  assertEqual(initData.actorRight.burstId, 0, "S1 右阵营 burstId")
  assertEqual(initData.actorRight.leaderCardId, 0, "S1 右阵营队长")
  assertEqual(#initData.neutral.unitList, 0, "S1 中立单位")
  assertEqual(#initData.buffs, 0, "S1 buffs")
  local stored = store.peek().battlePrepares["1"]
  assertTrue(stored ~= nil, "S1 prepare 响应已持久化")
  assertEqual(stored.initData.randomSeeds[4096], initData.randomSeeds[4096], "S1 持久化种子一致")

  local result = runRealBattle(initData)
  local expected = fixture.expected
  assertEqual(result.win, expected.win, "S1 金样胜负")
  assertEqual(result.stageId, expected.stageId, "S1 金样关卡")
  assertEqual(result.sceneType, expected.sceneType, "S1 金样场景")
  assertEqual(result.costTime, expected.costTime, "S1 金样耗时")
  assertEqual(result.battleData.totalFrame, expected.totalFrame, "S1 金样帧数")
  assertEqual(result.battleData.killMobCount, expected.killMobCount, "S1 金样击杀")
  for _, row in ipairs(expected.unitDamage) do
    local actual = damageRow(result, row.uid)
    assertTrue(actual ~= nil, "S1 金样单位存在 uid=" .. tostring(row.uid))
    assertEqual(actual.damage, row.damage, "S1 金样伤害 uid=" .. tostring(row.uid))
    assertEqual(actual.damaged, row.damaged, "S1 金样承伤 uid=" .. tostring(row.uid))
    assertEqual(actual.deadTime, row.deadTime, "S1 金样死亡帧 uid=" .. tostring(row.uid))
    assertEqual(actual.killedByUid, row.killedByUid, "S1 金样击杀者 uid=" .. tostring(row.uid))
    assertEqual(actual.unitInfo.id, row.unitInfo.id, "S1 金样配置 id uid=" .. tostring(row.uid))
    assertEqual(actual.unitInfo.fashionId, row.unitInfo.fashionId, "S1 金样时装 uid=" .. tostring(row.uid))
  end

  local challenge = battle.handlers.ChallengeStageReq(result)
  assertEqual(challenge.firstPass, true, "S1 首通")
  assertEqual(#challenge.FirstItemDrops, 4, "S1 首通奖励条数")
  assertEqual(challenge.FirstItemDrops[1].count, 200, "S1 首通钻石")
  assertEqual(challenge.info.hpPercent, 10000, "S1 满血通关")
  assertEqual(challenge.info.challengeCount, 1, "S1 挑战次数")
  profile = store.peek()
  assertEqual(profile.sceneInfos[1].currentStage, 50110103, "S1 进度前进")
  assertEqual(profile.passedStages["50110102"], true, "S1 已通关记录")
  assertEqual(itemCount(profile, 21000004), 95, "S1 体力扣费")
  assertEqual(itemCount(profile, 21000001), 200, "S1 钻石入账")

  local replay = battle.handlers.ChallengeStageReq(result)
  assertEqual(replay.firstPass, true, "S1 重放返回首次结果")
  profile = store.peek()
  assertEqual(itemCount(profile, 21000001), 200, "S1 重放不重复发奖")
  assertEqual(profile.stageInfos["50110102"].challengeCount, 1, "S1 重放不重复计数")
end

-- ---------------------------------------------------------------------------
-- S2: 关卡门槛——type∈{1,2}且有怪物组才支持，其余明确错误
-- ---------------------------------------------------------------------------
do
  local store = newStore(baseProfile())
  local battle = require("OfflineBattle").new(store)
  battle.initialize_profile()
  assertError("50110103", function()
    battle.handlers.PrepareBattleReq({stageId = 50110103, sceneType = 1, prepareStoreSceneType = 10000}, {sequence = 1})
  end, "S2 剧情关明确拒绝")
  assertError("99999999", function()
    battle.handlers.PrepareBattleReq({stageId = 99999999, sceneType = 1, prepareStoreSceneType = 10000}, {sequence = 2})
  end, "S2 未知关卡明确拒绝")
  local nextBattle = store.peek().nextBattleSeqId
  assertError("不属于请求场景", function()
    battle.handlers.PrepareBattleReq({stageId = 50130105, sceneType = 1, prepareStoreSceneType = 10000}, {sequence = 5})
  end, "S2 资源本不能以主线场景备战")
  assertEqual(itemCount(store.peek(), 21000004), 100, "S2 错场景备战不扣25体力")
  assertEqual(store.peek().nextBattleSeqId, nextBattle, "S2 错场景备战不分配序号")
  assertEqual(next(store.peek().battlePrepares), nil, "S2 错场景备战不保存记录")
  local tower = battle.handlers.PrepareBattleReq(
    {stageId = 50120101, sceneType = 2, prepareStoreSceneType = 10000}, {sequence = 3})
  assertEqual(tower.initData.sceneType, 2, "S2 sceneType 真实映射为爬塔")
  assertEqual(tower.initData.stageId, 50120101, "S2 塔关 stageId")
  assertEqual(tower.initData.actorRight.monsterGroupId, 50220101, "S2 塔关怪物组")
  assertEqual(itemCount(store.peek(), 21000004), 100, "S2 无 cost 关卡不扣体力")
  local limited = battle.handlers.PrepareBattleReq(
    {stageId = 50160011, sceneType = 51, prepareStoreSceneType = 10000}, {sequence = 4})
  assertEqual(limited.initData.limitFrame, 2700, "S2 limitFrame 优先关卡配置")
  assertEqual(limited.initData.sceneType, 51, "S2 sceneType 跟随 chapter_type")
  assertEqual(limited.initData.actorRight.monsterGroupId, 50280001, "S2 活动关怪物组")
end

-- ---------------------------------------------------------------------------
-- S3: 50110104 多卡编队（64 位 UID）+ 怪物组 50210102 + 真实胜利
-- ---------------------------------------------------------------------------
local store3
do
  store3 = newStore(baseProfile())
  local battle = require("OfflineBattle").new(store3)
  battle.initialize_profile()
  store3.mutate(function(profile)
    table.insert(profile.cardList, realCard(BIG_UID, 10000117))
  end)
  local formation = {
    stageId = 50110104, sceneType = 1, prepareStoreSceneType = 10000,
    cardUid2Pos = {[100001] = 101, [BIG_UID] = 102},
    leaderCardId = 10000117,
    burstOrderSetting = {{job = 5, cardList = {100001, BIG_UID}}},
  }
  local prepare = battle.handlers.PrepareBattleReq(formation, {sequence = 60})
  local initData = prepare.initData
  assertEqual(initData.seqId, 1, "S3 seqId")
  assertEqual(initData.stageId, 50110104, "S3 stageId")
  assertEqual(initData.sceneType, 1, "S3 sceneType")
  assertEqual(initData.actorRight.monsterGroupId, 50210102, "S3 怪物组 50210102")
  assertEqual(#initData.actorRight.unitList, 0, "S3 敌人由配置生成")
  assertEqual(#initData.actorLeft.unitList, 2, "S3 双卡编队")
  local first, second = initData.actorLeft.unitList[1], initData.actorLeft.unitList[2]
  assertEqual(first.uid, 100001, "S3 单位1 uid")
  assertEqual(first.pos, 101, "S3 单位1 站位")
  assertEqual(first.id, 10000227, "S3 单位1 卡 id")
  assertEqual(second.uid, BIG_UID, "S3 单位2 64 位 uid 精确")
  assertEqual(second.pos, 102, "S3 单位2 站位")
  assertEqual(second.id, 10000117, "S3 单位2 卡 id")
  assertEqual(second.uin, 10001, "S3 单位2 uin")
  local secondConfig = TableData.GetConfig(10000117, "BaseCard")
  assertEqual(second.level, secondConfig.level, "S3 单位2 等级来自卡")
  assertEqual(second.quality, secondConfig.quality, "S3 单位2 突破来自卡")
  assertEqual(second.grade, secondConfig.grade, "S3 单位2 觉醒来自卡")
  assertEqual(second.fashionId, secondConfig.fashion_id, "S3 单位2 时装")
  assertTrue(second.hp > 0 and second.hp == second.maxHp, "S3 单位2 满血")
  assertEqual(#second.skillLevels, 3, "S3 单位2 技能数量")
  assertEqual(initData.actorLeft.leaderCardId, 10000117, "S3 队长切换")
  assertEqual(initData.actorLeft.burstOrderSetting[1].cardList[2], BIG_UID, "S3 总攻含 64 位 uid")
  local storedPrepare = store3.peek().battlePrepares["1"]
  assertTrue(storedPrepare ~= nil, "S3 prepare 已持久化")
  assertEqual(#storedPrepare.initData.randomSeeds, 4096, "S3 持久化种子可复现")

  local result = runRealBattle(initData)
  assertEqual(result.win, true, "S3 真实战斗胜利")
  assertEqual(result.seqId, 1, "S3 结算 seqId 一致")
  assertEqual(result.stageId, 50110104, "S3 结算 stageId 一致")
  assertEqual(result.sceneType, 1, "S3 结算 sceneType 一致")
  assertEqual(result.battleData.killMobCount, 4, "S3 击杀 4 只怪")
  local monsterUids = {}
  for _, row in ipairs(result.battleData.unitDamage) do
    if row.camp == 2 then
      monsterUids[row.uid] = row.unitInfo.id
    end
  end
  local expectedMonsters = {[10003] = 31010201, [10004] = 31010202, [10005] = 31010203, [10006] = 31010204}
  for uid, monsterId in pairs(expectedMonsters) do
    assertEqual(monsterUids[uid], monsterId, "S3 怪物 uid=" .. uid .. " 配置")
  end
  assertTrue(damageRow(result, 100001) ~= nil, "S3 卡1 参战")
  assertTrue(damageRow(result, BIG_UID) ~= nil, "S3 卡2 参战")
  assertEqual(result.battleData.totalFrame, 171, "S3 金样帧数")
  local teamDamage = (damageRow(result, 100001).damage or 0) + (damageRow(result, BIG_UID).damage or 0)
  assertEqual(teamDamage, 2436, "S3 金样总伤害")

  local challenge = battle.handlers.ChallengeStageReq(result)
  assertEqual(challenge.firstPass, true, "S3 首通")
  assertEqual(challenge.info.hpPercent, 10000, "S3 通关血量")
  local profile = store3.peek()
  assertEqual(profile.sceneInfos[1].currentStage, 50110105, "S3 进度到 50110105")
  assertEqual(profile.passedStages["50110104"], true, "S3 已通关")
  assertEqual(itemCount(profile, 21000004), 95, "S3 体力 95")

  local replay = battle.handlers.ChallengeStageReq(result)
  assertEqual(replay.firstPass, true, "S3 重放一致")
  assertEqual(itemCount(store3.peek(), 21000001), 200, "S3 重放不重复发奖")

  local secondPrepare = battle.handlers.PrepareBattleReq(formation, {sequence = 61})
  assertEqual(secondPrepare.initData.seqId, 2, "S3 第二次 prepare")
  assertError("50110105", function()
    battle.handlers.ChallengeStageReq({
      seqId = 2, stageId = 50110105, sceneType = 1, win = true,
      battleData = {initData = secondPrepare.initData, totalFrame = 1, killMobCount = 0},
    })
  end, "S3 结算 stageId 与备战不一致")
  assertError("50110104", function()
    battle.handlers.ChallengeStageReq({
      seqId = 2, stageId = 50110104, sceneType = 2, win = true,
      battleData = {initData = secondPrepare.initData, totalFrame = 1, killMobCount = 0},
    })
  end, "S3 结算 sceneType 与备战不一致")
  local secondResult = runRealBattle(secondPrepare.initData)
  assertEqual(secondResult.battleData.totalFrame, result.battleData.totalFrame, "S3 同种子同编队结果可复现")
  local secondChallenge = battle.handlers.ChallengeStageReq(secondResult)
  assertEqual(secondChallenge.firstPass, false, "S3 重复通关非首通")
  assertEqual(#secondChallenge.FirstItemDrops, 0, "S3 重复通关无首通奖")
  profile = store3.peek()
  assertEqual(profile.stageInfos["50110104"].challengeCount, 2, "S3 挑战计数")
  assertEqual(itemCount(profile, 21000001), 200, "S3 重复通关不再发钻")
  assertEqual(itemCount(profile, 21000004), 90, "S3 体力 90")
end

-- ---------------------------------------------------------------------------
-- S4: 跨重启——seqId 继续、旧结算幂等、prepare/进度不丢
-- ---------------------------------------------------------------------------
do
  local restarted = require("OfflineBattle").new(store3)
  restarted.initialize_profile()
  local profile = store3.peek()
  assertEqual(profile.passedStages["50110104"], true, "S4 重启后通关记录保留")
  assertTrue(profile.battlePrepares["1"] ~= nil, "S4 重启后 prepare 保留")
  assertEqual(profile.sceneInfos[1].currentStage, 50110105, "S4 重启后进度保留")
  local prepare = restarted.handlers.PrepareBattleReq({
    stageId = 50110104, sceneType = 1, prepareStoreSceneType = 10000,
    cardUid2Pos = {[100001] = 101, [BIG_UID] = 102},
    leaderCardId = 10000117,
    burstOrderSetting = {{job = 5, cardList = {100001, BIG_UID}}},
  }, {sequence = 1})
  assertEqual(prepare.initData.seqId, 3, "S4 重启后 seqId 继续递增")
  assertEqual(itemCount(store3.peek(), 21000004), 85, "S4 体力 85")
  local before = store3.peek()
  local replay = restarted.handlers.ChallengeStageReq({
    seqId = 1, stageId = 50110104, sceneType = 1, win = true, abort = false,
    costTime = 7, battleData = {initData = prepare.initData, totalFrame = 1, killMobCount = 4},
  })
  assertEqual(replay.firstPass, true, "S4 旧 seqId 返回首次结果")
  local after = store3.peek()
  assertEqual(itemCount(after, 21000001), itemCount(before, 21000001), "S4 旧结算不重复发奖")
  assertEqual(after.stageInfos["50110104"].challengeCount, 2, "S4 旧结算不重复计数")
  assertEqual(after.nextBattleSeqId, 4, "S4 seq 分配不回头")
end

-- ---------------------------------------------------------------------------
-- S5: 真实败北 + 撤退 + 失败重放（关卡 50110202 / 怪物组 50210201）
-- ---------------------------------------------------------------------------
do
  local profile = baseProfile()
  profile.cardList = {realCard(100555, 10000117)}
  local store = newStore(profile)
  local battle = require("OfflineBattle").new(store)
  battle.initialize_profile()
  local saved = store.peek()
  assertEqual(#saved.cardList, 1, "S5 不补 fixture 卡")
  assertEqual(saved.prepare[10000].cardUid2Pos[100555], 101, "S5 默认编队迁移到首张真实卡")
  assertEqual(saved.prepare[10000].leaderCardId, 10000117, "S5 默认队长迁移")

  local prepare = battle.handlers.PrepareBattleReq({
    stageId = 50110202, sceneType = 1, prepareStoreSceneType = 10000,
    cardUid2Pos = {[100555] = 101}, leaderCardId = 10000117,
    burstOrderSetting = {{job = 5, cardList = {100555}}},
  }, {sequence = 70})
  assertEqual(prepare.initData.actorRight.monsterGroupId, 50210201, "S5 怪物组 50210201")
  assertEqual(#prepare.initData.actorLeft.unitList, 1, "S5 单卡")
  local result = runRealBattle(prepare.initData)
  assertEqual(result.win, false, "S5 真实战斗败北")
  assertEqual(result.battleData.totalFrame, 658, "S5 金样帧数")
  assertEqual(result.battleData.killMobCount, 1, "S5 金样击杀")
  local challenge = battle.handlers.ChallengeStageReq(result)
  assertEqual(challenge.win, false, "S5 结算失败")
  assertEqual(challenge.firstPass, false, "S5 失败非首通")
  assertEqual(challenge.info.hpPercent, 0, "S5 失败血量 0")
  assertEqual(#challenge.FirstItemDrops, 0, "S5 失败无首通奖")
  assertEqual(challenge.info.challengeCount, 1, "S5 失败计数")
  local savedAfter = store.peek()
  assertEqual(savedAfter.sceneInfos[1].currentStage, 50110102, "S5 失败不推进进度")
  assertEqual(savedAfter.passedStages["50110202"], nil, "S5 失败不记通关")
  assertEqual(itemCount(savedAfter, 21000001), 0, "S5 失败不发钻")
  assertEqual(itemCount(savedAfter, 21000004), 90, "S5 失败仍扣体力(prepare cost=10)")

  local abortPrepare = battle.handlers.PrepareBattleReq({
    stageId = 50110202, sceneType = 1, prepareStoreSceneType = 10000,
    cardUid2Pos = {[100555] = 101}, leaderCardId = 10000117,
    burstOrderSetting = {{job = 5, cardList = {100555}}},
  }, {sequence = 71})
  local aborted = battle.handlers.ChallengeStageReq({
    seqId = abortPrepare.initData.seqId, stageId = 50110202, sceneType = 1,
    win = true, abort = true, costTime = 1,
    battleData = {initData = abortPrepare.initData, totalFrame = 10, killMobCount = 0},
  })
  assertEqual(aborted.win, false, "S5 撤退按失败结算")
  assertEqual(aborted.firstPass, false, "S5 撤退非首通")
  assertEqual(aborted.info.hpPercent, 0, "S5 撤退血量 0")
  assertEqual(aborted.info.challengeCount, 2, "S5 撤退计数")
  assertEqual(store.peek().passedStages["50110202"], nil, "S5 撤退不记通关")

  local replay = battle.handlers.ChallengeStageReq(result)
  assertEqual(replay.win, false, "S5 失败重放一致")
  assertEqual(replay.firstPass, false, "S5 失败重放非首通")
  assertEqual(store.peek().stageInfos["50110202"].challengeCount, 2, "S5 失败重放不重复计数")
end

-- ---------------------------------------------------------------------------
-- S6: 编队迁移不覆盖用户已保存编队；旧 fixture 默认编队迁移到首张真实卡
-- ---------------------------------------------------------------------------
do
  local profile = baseProfile()
  profile.cardList = {realCard(777001, 10000117)}
  profile.prepare = {[10000] = {
    uin = 10001, uid = 10000, sceneType = 1, stageId = 50110104,
    cardUid2Pos = {[777001] = 205}, buildUid2Pos = {}, specialArray = {},
    leaderCardId = 10000117, burstOrderSetting = {},
  }}
  local store = newStore(profile)
  local battle = require("OfflineBattle").new(store)
  battle.initialize_profile()
  local saved = store.peek()
  assertEqual(saved.prepare[10000].cardUid2Pos[777001], 205, "S6 用户编队不被覆盖")
  assertEqual(saved.prepare[10000].leaderCardId, 10000117, "S6 用户队长保留")
  local prepareInfo = battle.handlers.GetStagePrepareInfoReq({sceneType = 1, stageId = 50110104, prepareStoreSceneType = 10000})
  assertEqual(prepareInfo.info.cardUid2Pos[777001], 205, "S6 查询返回用户编队")
end

do
  local profile = baseProfile()
  profile.cardList = {realCard(777001, 10000117)}
  profile.prepare = {[10000] = {
    uin = 10001, uid = 10000, sceneType = 1, stageId = 50110102,
    cardUid2Pos = {[100001] = 101}, buildUid2Pos = {}, specialArray = {},
    leaderCardId = 10000227,
    burstOrderSetting = {{job = 5, cardList = {100001}}},
  }}
  local store = newStore(profile)
  local battle = require("OfflineBattle").new(store)
  battle.initialize_profile()
  local saved = store.peek()
  assertEqual(saved.prepare[10000].cardUid2Pos[777001], 101, "S6 失效 fixture 编队迁移到首张真实卡")
  assertEqual(saved.prepare[10000].cardUid2Pos[100001], nil, "S6 不再引用不存在的卡")
  assertEqual(saved.prepare[10000].leaderCardId, 10000117, "S6 队长迁移")
end

-- ---------------------------------------------------------------------------
-- S7: 编队校验——未知卡与空编队明确错误
-- ---------------------------------------------------------------------------
do
  local store = newStore(baseProfile())
  local battle = require("OfflineBattle").new(store)
  battle.initialize_profile()
  assertError("424242", function()
    battle.handlers.PrepareBattleReq({
      stageId = 50110104, sceneType = 1, prepareStoreSceneType = 10000,
      cardUid2Pos = {[100001] = 101, [424242] = 102}, leaderCardId = 10000227,
    }, {sequence = 80})
  end, "S7 编队含未拥有卡明确错误")
  assertError("编队", function()
    battle.handlers.PrepareBattleReq({
      stageId = 50110104, sceneType = 1, prepareStoreSceneType = 10000,
      cardUid2Pos = {}, leaderCardId = 0,
    }, {sequence = 81})
  end, "S7 空编队明确错误")
end

-- ---------------------------------------------------------------------------
-- S8: 50110308 新怪物组 50210305 与地图 10603 的确定性回归
-- ---------------------------------------------------------------------------
do
  local profile = baseProfile()
  profile.sceneInfos[1].currentChapter = 50000103
  profile.sceneInfos[1].currentStage = 50110308
  profile.sceneInfos[1].curChapterInfo = {chapterId = 50000103, stages = {}, stageOpenProgress = 50110308}
  profile.cardList = {
    realCard(88101, 10000117, {level = 70, quality = 1, grade = 0}),
    realCard(88102, 10000143, {level = 70, quality = 1, grade = 0}),
    realCard(88103, 10000104, {level = 70, quality = 1, grade = 5}),
    realCard(88104, 10000140, {level = 60, quality = 1, grade = 5}),
    realCard(88105, 10000106, {level = 70, quality = 1, grade = 0}),
    realCard(88106, 10000155, {level = 70, quality = 1, grade = 0}),
    realCard(88107, 10000119, {level = 2, quality = 0, grade = 5}),
    realCard(88108, 10000126, {level = 50, quality = 1, grade = 0}),
  }
  local store = newStore(profile)
  local battle = require("OfflineBattle").new(store)
  battle.initialize_profile()
  local prepare = battle.handlers.PrepareBattleReq({
    stageId = 50110308, sceneType = 1, prepareStoreSceneType = 10000,
    cardUid2Pos = {
      [88101] = 104, [88102] = 202, [88103] = 204, [88104] = 206,
      [88105] = 301, [88106] = 306, [88107] = 501, [88108] = 503,
    },
    leaderCardId = 10000119,
  }, {sequence = 90})
  assertEqual(prepare.initData.mapId, 10603, "S8 地图来自真实关卡配置")
  assertEqual(prepare.initData.actorRight.monsterGroupId, 50210305, "S8 新怪物组")
  assertEqual(#prepare.initData.actorLeft.unitList, 8, "S8 八卡编队")
  local result = runRealBattle(prepare.initData)
  assertEqual(result.stageId, 50110308, "S8 结算关卡")
  assertEqual(result.sceneType, 1, "S8 结算场景")
  assertTrue(result.battleData.totalFrame > 0, "S8 原战斗内核产生真实帧")
  local monsters = {}
  for _, row in ipairs(result.battleData.unitDamage) do
    if row.camp == 2 then
      monsters[row.unitInfo.id] = true
    end
  end
  for id = 31030501, 31030506 do
    assertTrue(monsters[id] == true, "S8 怪物配置存在：" .. tostring(id))
  end
  local repeated = runRealBattle(prepare.initData)
  assertEqual(repeated.win, result.win, "S8 同种子同编队胜负一致")
  assertEqual(repeated.battleData.totalFrame, result.battleData.totalFrame, "S8 同种子同编队帧数一致")
  assertEqual(repeated.battleData.killMobCount, result.battleData.killMobCount, "S8 击杀数可复现")
  local challenge = battle.handlers.ChallengeStageReq(result)
  assertEqual(challenge.win, result.win, "S8 结算胜负与内核一致")
  assertEqual(challenge.firstPass, result.win, "S8 首通标记与胜负一致")
  assertEqual(challenge.info.challengeCount, 1, "S8 只记一次挑战")
  assertEqual(itemCount(store.peek(), 21000004), 85, "S8 真实配置扣 15 体力")
  local replay = battle.handlers.ChallengeStageReq(result)
  assertEqual(replay.firstPass, challenge.firstPass, "S8 重放首通标记一致")
  assertEqual(store.peek().stageInfos["50110308"].challengeCount, 1, "S8 重放不重复计数")
end

-- ---------------------------------------------------------------------------
-- S9: 真实剧情关与剧情完成记录，不使用 seqId 或虚构 battleData
-- ---------------------------------------------------------------------------
do
  local profile = baseProfile()
  profile.sceneInfos[1].currentChapter = 50000103
  profile.sceneInfos[1].currentStage = 50110310
  profile.sceneInfos[1].curChapterInfo = {chapterId = 50000103, stages = {}, stageOpenProgress = 50110310}
  profile.sceneInfos[1].totalPassed = 9
  profile.plotIdLst = {10303}
  local store = newStore(profile)
  local battle = require("OfflineBattle").new(store)
  battle.initialize_profile()
  local result = battle.handlers.ChallengeStageReq({stageId = 50110310, sceneType = 1, win = true})
  assertEqual(result.firstPass, true, "S9 真实剧情首通")
  assertEqual(result.battleData, nil, "S9 不虚构战斗数据")
  assertEqual(#result.FirstItemDrops, 4, "S9 真实首通奖励")
  assertEqual(itemCount(store.peek(), 21000004), 85, "S9 真实剧情体力消耗")
  assertEqual(store.peek().sceneInfos[1].currentChapter, 50000104, "S9 解锁真实下一章")
  assertEqual(store.peek().sceneInfos[1].currentStage, 50110401, "S9 开放下一章首关")
  assertEqual(store.peek().sceneInfos[1].totalPassed, 0, "S9 新章节通过数量从零开始")
  assertEqual(store.peek().chapters[50000103].stages[1].stageId, 50110310, "S9 保留旧章通关记录")
  assertEqual(store.peek().chapters[50000104].stageOpenProgress, 50110401, "S9 持久化下一章开放进度")
  store.peek().sceneInfos[1].currentChapter = 50000103
  store.peek().sceneInfos[1].currentStage = 0
  store.peek().selfDetail.currentStage = 0
  battle.initialize_profile()
  assertEqual(store.peek().sceneInfos[1].currentChapter, 50000104, "S9 旧完成档迁移解锁下一章")
  assertEqual(store.peek().sceneInfos[1].currentStage, 50110401, "S9 旧完成档迁移到下一章首关")
  assertEqual(store.peek().chapters[50000103].stages[1].stageId, 50110310, "S9 迁移保留旧章记录")
  local replay = battle.handlers.ChallengeStageReq({stageId = 50110310, sceneType = 1, win = true})
  assertEqual(replay.firstPass, true, "S9 剧情重放返回首次结果")
  assertEqual(itemCount(store.peek(), 21000004), 85, "S9 重放不重复扣体力")
  local finished = battle.handlers.FinishPlotReq({plotId = 10304}, {sequence = 1})
  assertEqual(finished.plotId, 10304, "S9 真实剧情完成 ID")
  assertEqual(#finished.rewards, 0, "S9 10304 没有额外剧情奖励")
  assertEqual(store.peek().plotIdLst[2], 10304, "S9 剧情完成记录持久化")
  local reward = battle.handlers.FinishPlotReq({stepIds = {1040603007}, skip = true}, {sequence = 2})
  assertEqual(reward.rewards[1].itemId, 21150001, "S9 真实奖励对话物品")
  assertEqual(itemCount(store.peek(), 21150001), 1, "S9 奖励对话入账一次")
  local nextReward = battle.handlers.FinishPlotReq({stepIds = {1040603007}, skip = true}, {sequence = 3})
  assertEqual(#nextReward.rewards, 0, "S9 奖励对话不重复发放")
  assertEqual(itemCount(store.peek(), 21150001), 1, "S9 奖励对话重复请求不重复入账")
end

print("OFFLINE_BATTLE_GENERAL_LUA_OK")
