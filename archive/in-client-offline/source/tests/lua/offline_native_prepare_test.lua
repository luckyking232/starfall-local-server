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
  sceneInfos = {{sceneType = 1, currentChapter = 50000101, totalPassed = 1, currentStage = 50110102}},
  nextBattleSeqId = 1,
  processed_battles = {},
  battleResults = {},
}
local store = {}
store.load = function() return clone(savedProfile) end
store.save = function(profile) savedProfile = clone(profile) end

local battle = require("OfflineBattle").new(store)
battle.initialize_profile()
local response = battle.handlers.PrepareBattleReq({stageId = 50110102, sceneType = 1, prepareStoreSceneType = 10000}, {sequence = 50})
local unit = response.initData.actorLeft.unitList[1]
assert(unit.hp > 0 and unit.maxHp == unit.hp, "native max hp must be positive")
assert(unit.uin == 10001, "unit uin")
assert(unit.skill2Level == nil, "wire skill map removed")
assert(#unit.skillLevels > 0, "wire skillLevels must not be empty")
assert(response.initData.seqId == 1, "seq id")
savedProfile.wearInfos = {
  {job = 1, sealIds = {21171101}, bigSealLevel = 0, bigSealQuality = 0, bigSealAddUpLevel = 0},
  {job = 5, sealIds = {21174301}, bigSealLevel = 10, bigSealQuality = 0, bigSealAddUpLevel = 1},
}
local equipped = battle.handlers.PrepareBattleReq({stageId = 50110102, sceneType = 1, prepareStoreSceneType = 10000}, {sequence = 51})
local allied = equipped.initData.actorLeft
assert(table.concat(allied.allSealIds, ",") == "21171101,21174301", "prepare uses saved small seals")
assert(table.concat(allied.sealBigAttrs, ",") == "1:0:0:0,5:10:0:1", "prepare serializes the actual large-seal fields")
assert(#equipped.initData.actorRight.allSealIds == 0 and #equipped.initData.actorRight.sealBigAttrs == 0,
  "the other actor receives no player seal data")

local params = {allSealIds = allied.allSealIds, sealBigAttrs = allied.sealBigAttrs}
local fixtureCard = savedProfile.cardList[1]
local equippedCard = CardData.CalculatorCardAttr(fixtureCard, params)
local plainCard = CardData.CalculatorCardAttr(fixtureCard, {})
local bigOnly = CardData.CalculatorCardAttr(fixtureCard, {sealBigAttrs = allied.sealBigAttrs})
local smallSealConfig = TableData.GetConfig(21174301, "BaseSeal")
local sealHp = tonumber(smallSealConfig.value[1]:match(":(%d+)$"))
assert(smallSealConfig.value[1]:find(":40000102:", 1, true), "job-5 fixture must add HP")
assert(equippedCard[40000102] - bigOnly[40000102] == math.floor(sealHp * 1.1), "original amplification floors only the small seal")
assert(equippedCard[40000102] > plainCard[40000102] and allied.unitList[1].maxHp == equippedCard[40000102],
  "prepare and the original algorithm agree on one application of equipped attributes")
local otherJob = {allSealIds = {21171101}, sealBigAttrs = {"1:0:0:0"}}
assert(CardData.CalculatorCardAttr(fixtureCard, otherJob)[40000103] == plainCard[40000103],
  "a seal from another profession adds no attributes")
local a, b = {id = 36000001}, {id = 13000001}
for _, unitData in ipairs({a, b}) do
  local before = CardData.CalculatorCardAttr(unitData, {})
  local after = CardData.CalculatorCardAttr(unitData, params)
  for attribute, value in pairs(before) do
    assert(after[attribute] == value, "monsters and buildings ignore all player seals")
  end
end
print("NATIVE_PREPARE_OK", unit.hp, #unit.skillLevels)
