local root = arg[1]
local game = arg[2]
package.path = game .. "/?.lua;" .. root .. "/patches/lua/?.lua;" .. package.path

Vector2 = setmetatable({}, {__call = function(_self, x, y) return {x = x, y = y} end})
Vector3 = setmetatable({
  one = setmetatable({x = 1, y = 1, z = 1}, {__mul = function(left, right)
    local vector = type(left) == "table" and left or right
    local scalar = type(left) == "number" and left or right
    return Vector3(vector.x * scalar, vector.y * scalar, vector.z * scalar)
  end}),
}, {__call = function(_self, x, y, z) return {x = x, y = y, z = z} end})

local hostPrint = print
require("Util")
print = hostPrint
require("GlobalConst")
Proto = require("Proto")
require("AbyssExploreConst")
TableData = require("TableData")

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
  if value ~= true then error((message or "expected true") .. ": " .. tostring(value), 2) end
end

local saved = {
  actor = {uin = 54321001, level = 21, exp = 210},
  sceneInfos = {{sceneType = 1, currentChapter = 50000104, currentStage = 50110401}},
}
local revision = 0
local store = {
  load = function() return clone(saved) end,
  save = function(profile)
    saved = clone(profile)
    revision = revision + 1
    return revision
  end,
  revision = function() return revision end,
}

local features = {}
ActorData = {
  GetFeatureIsUnlock = function(id) return features[id] == true end,
  UpdateOpenFeature = function(ids)
    for _, id in ipairs(ids) do features[id] = true end
  end,
  GetLevel = function() return 21 end,
}
EnterClampUtil = require("EnterClampUtil")
CS = {UnityEngine = {Vector2Int = function(x, y) return {x = x, y = y} end}}
Mathf = {FloorToInt = function(value) return math.floor(value) end}
LoginData = {GetCurServerTime = function() return 0 end}

local listeners = {}
local sent = {}
Net = {
  AddListener = function(name, callback) listeners[name] = callback end,
  RemoveListener = function(name) listeners[name] = nil end,
  Send = function(name, msg) table.insert(sent, {name = name, msg = msg}) end,
}
AbyssExploreData = require("AbyssExploreData")
AbyssExploreMgr = {Dispatch = function() end}
FloatTipsUtil = {ShowWarnTips = function(text)
  FloatTipsUtil.lastText = text
end}

local exploration = require("OfflineExploration").new(store, true)
exploration.initialize_profile()
local expectedTide = {
  [61] = {50001001, 50180001, 50180003},
  [62] = {50001002, 50180011, 50180013},
  [63] = {50001003, 50180021, 50180023},
}
for sceneType, expected in pairs(expectedTide) do
  local found
  for _, info in ipairs(saved.sceneInfos) do
    if info.sceneType == sceneType then found = info break end
  end
  assertTrue(found ~= nil, "missing tide scene " .. tostring(sceneType))
  assertEqual(found.currentChapter, expected[1], "real tide chapter")
  assertEqual(found.currentStage, expected[2], "real tide first stage")
  assertEqual(found.maxStageId, expected[3], "real tide last stage")
  assertEqual(found.totalPassed, 0, "no fabricated tide clear")
  assertEqual(found.currentStageOpen, true, "local initial stage is playable")
  assertEqual(found.localSimulation, true, "tide uses a local time interval")
  assertTrue(found.sceneCloseStamp > found.sceneOpenStamp, "tide interval is valid")
end
assertEqual(saved.sceneInfos[1].currentStage, 50110401, "mainline is unchanged by tide initialization")
assertEqual(saved.manorExploration.frostInfo, nil, "frost state is owned by OfflineFrost")
local response = exploration.handlers.GetManorInfoReq({mapId = 75000001})
assertEqual(exploration.localSimulation, true, "local exploration is explicitly simulated")
assertEqual(exploration.reconstructed, true, "local exploration is explicitly reconstructed")
assertEqual(response.manorInfo.uin, 54321001, "keep the real local actor")
assertEqual(response.manorInfo.mapId, 75000001, "real abyss map id")
assertEqual(response.manorInfo.coordinate, "-3:-31", "real first site coordinate")
assertEqual(response.manorInfo.rookieFinished, true, "old player mode skips only the unfinished local introduction")
assertEqual(response.manorInfo.rookieReward, false, "no fabricated rookie reward")
assertEqual(saved.actor.level, 21, "local entry must not change the real actor level")
assertEqual(features[10305], true, "old player local feature flag is explicit")
assertEqual(saved.manorExploration.entryMode, "local_reconstructed", "local bypass is not official progression")
assertEqual(saved.manorSimple, nil, "archived simple manor snapshot is untouched")
assertEqual(#response.allEvents, 1, "only the original dispatch event is returned")
assertEqual(#response.featureSchedules, 2, "tide and frost have explicit local schedules")
for _, schedule in ipairs(response.featureSchedules) do
  assertTrue(schedule.eventType == 4 or schedule.eventType == 15, "only real tide/frost event types are scheduled")
  assertEqual(schedule.open, true, "local feature is available")
  assertEqual(schedule.startTime, 0, "local feature has a concrete start time")
  assertEqual(schedule.endTime, saved.manorExploration.featureEndStamp, "local schedule end is persistent")
end
local featureSchedules = exploration.handlers.GetManorFeatureScheduleReq({})
assertEqual(#featureSchedules.featureSchedules, 2, "feature schedule RPC returns the same local intervals")
assertEqual(featureSchedules.featureSchedules[1].startTime, 0, "schedule RPC cannot return a nil start time")
assertEqual(type(response.manorInfo.actCoordinates), "table", "activity coordinates are present")
assertTrue(FloatTipsUtil.lastText:find("本地重建探索", 1, true) ~= nil, "local reconstruction is visible")

assertEqual(TableData.GetConfig(75900001, "BaseManorGrid", true), nil, "old experimental grid is absent")
assertEqual(TableData.GetConfig(76900001, "BaseManorEvent", true), nil, "old experimental event is absent")
assertEqual(TableData.GetConfig(75101000, "BaseManorGrid").show_site, nil, "original first-site grid is unchanged")
assertEqual(TableData.GetConfig(76201101, "BaseManorEvent").type, 13, "original rogue entry config is unchanged")
local dispatchEvent = response.allEvents[1]
assertEqual(dispatchEvent.eventId, 76201103, "original dispatch event id")
assertEqual(dispatchEvent.gridId, 75101103, "original dispatch grid id")
assertEqual(dispatchEvent.coordinate, "-17:21", "original dispatch coordinate")
assertEqual(TableData.GetConfig(dispatchEvent.eventId, "BaseManorEvent").type,
  AbyssExploreEventID.EXPLORE_AFK, "original dispatch event type")
assertEqual(TableData.GetConfig(dispatchEvent.eventId, "BaseManorEvent").map_sub_id, 7,
  "original dispatch subarea is preserved")
local dispatchTrigger = exploration.handlers.ManorTriggerEventReq({
  eventId = 76201103, gridId = 75101103, mapSubId = 7,
})
assertEqual(dispatchTrigger.event.eventId, 76201103, "dispatch trigger returns the original event")
assertEqual(dispatchTrigger.event.coordinate, "-17:21", "dispatch trigger preserves position")
assertEqual(dispatchTrigger.actionValueRecoverStamp, 0, "dispatch trigger does not fabricate action value")
assertEqual(dispatchTrigger.plotValueRecoverStamp, 0, "dispatch trigger does not fabricate plot value")

local service = require("AbyssExploreService")
service.Init()
listeners[Proto.MsgName.GetManorInfoRsp](response)
assertEqual(AbyssExploreData.GetAllEvents()[76900001], nil, "client never receives the experimental event")
local dispatchInfo = AbyssExploreData.GetAllEvents()[dispatchEvent.eventId]
assertEqual(dispatchInfo.type, AbyssExploreEventID.EXPLORE_AFK, "original parser sees the dispatch event")
assertEqual(dispatchInfo.gridId, 75101103, "original parser keeps the response grid id")
assertEqual(dispatchInfo.positions[1].x, -17, "dispatch event x coordinate")
assertEqual(dispatchInfo.positions[1].y, 21, "dispatch event y coordinate")
assertEqual(dispatchInfo.noPosition, false, "dispatch event has a map position")
dispatchInfo.gridId = nil
AbyssExploreMgr.Exists = function() return true end
service.TriggerEventReq(dispatchInfo.gridId, "-16:20", dispatchInfo.eventId, 7, "")
local actualTrigger = sent[#sent]
assertEqual(actualTrigger.name, "ManorTriggerEventReq", "original service sends the dispatch trigger")
assertEqual(actualTrigger.msg.gridId, nil, "original resident event omits its grid id after local map initialization")
assertEqual(actualTrigger.msg.eventId, 76201103, "original service retains the dispatch event id")
local residentTrigger = exploration.handlers.ManorTriggerEventReq(actualTrigger.msg)
assertEqual(residentTrigger.event.gridId, 75101103, "known resident config supplies the response grid id")
listeners[Proto.MsgName.ManorTriggerEventRsp](residentTrigger)
local residentInfo = AbyssExploreData.GetAllEvents()[76201103]
assertEqual(residentInfo.type, 18, "original trigger response parser retains dispatch type")
assertEqual(residentInfo.positions[1].x, -17, "original trigger response parser retains dispatch position")
assertEqual(residentInfo.gridId, 75101103, "original trigger response parser accepts the real grid id")
assertEqual(pcall(exploration.handlers.ManorTriggerEventReq, {eventId = 76201103, gridId = 75101104, mapSubId = 7}),
  false, "an explicit wrong grid is rejected")
assertEqual(pcall(exploration.handlers.ManorTriggerEventReq, {eventId = 76201103, mapSubId = 1}),
  false, "an omitted grid cannot spoof another subarea")
assertEqual(pcall(exploration.handlers.ManorTriggerEventReq, {eventId = 76201104, mapSubId = 4}),
  false, "an unrelated resident event is still rejected")

local beforeInvalid = revision
local ok = pcall(exploration.handlers.GetManorInfoReq, {mapId = 75000101})
assertEqual(ok, false, "unsupported maps are rejected explicitly")
assertEqual(revision, beforeInvalid, "unsupported map does not write the profile")
ok = pcall(exploration.handlers.ManorReportPositionReq, {mapId = 75000001, coordinate = "bad"})
assertEqual(ok, false, "invalid coordinates are rejected")
assertEqual(revision, beforeInvalid, "invalid coordinates do not write the profile")
local acknowledgement = exploration.handlers.ManorReportPositionReq({mapId = 75000001, coordinate = "-2:-29"})
assertEqual(type(acknowledgement), "table", "position acknowledgement has the original empty response shape")
assertEqual(revision, beforeInvalid + 1, "a changed position is persisted once")
assertEqual(saved.manorExploration.coordinate, "-2:-29", "reported position is saved")
local unchanged = exploration.handlers.ManorReportPositionReq({mapId = 75000001, coordinate = "-2:-29"})
assertEqual(type(unchanged), "table", "repeated position acknowledgement is valid")
assertEqual(revision, beforeInvalid + 1, "same position is not saved twice")
local restored = exploration.handlers.GetManorInfoReq({mapId = 75000001})
assertEqual(restored.manorInfo.coordinate, "-2:-29", "saved position is restored")
assertEqual(restored.allEvents[1].coordinate, "-17:21", "dispatch does not follow the player")

print("OFFLINE_EXPLORATION_LUA_OK")
