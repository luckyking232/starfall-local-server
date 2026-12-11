return function(root, case, directory, flush, eq)
  local source = root .. "/outputs/game-source-134405/"
  package.path = source .. "?.lua;" .. package.path
  local function noop() end
  local hostCS, hostPrint = CS, print
  CS = nil
  dofile(source .. "Util.lua")
  CS, print = hostCS, hostPrint
  PrintTable, printWarning, printError = noop, noop, noop
  package.loaded.ErrorCode = {DealError = noop}
  package.loaded.Proto = dofile(source .. "Proto.lua")
  package.loaded.pb = {load = function() return true end}
  local binary, schema = dofile(root .. "/tests/lua/music_host_pb.lua")(dofile(source .. "Protoc.lua"))
  package.loaded.pb, package.loaded.Protoc = binary, schema
  package.preload.MsgWaiter = nil
  for name in pairs(package.preload) do
    if name:match("^Offline") and name ~= "OfflineMail" then package.preload[name] = nil end
  end
  CS.LuaSocketManager = {Singleton = {InitLua = noop, Send = function() error("offline transport used a socket") end}}
  local disk = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(directory)
  CS.System = {IO = disk}
  Application = CS.UnityEngine.Application
  COMMON_ITEM_ID = {ENERGY = 21000004}
  local realOpen = io.open
  io.open = function(path, mode)
    if path == "/mem/offline_trace.txt" then return realOpen(directory .. "/trace.txt", mode) end
    return realOpen(path, mode)
  end
  Json, TableData = require("Json"), require("TableData")
  Net = dofile(source .. "Net.lua")
  package.loaded.Net = Net
  dofile(source .. "ActorData.lua")
  local uin, cardUid = 9007199254741001, 90071992547410011
  ActorData.GetUin, ActorData.GetLevel, ActorData.GetExp = function() return uin end, function() return 1 end,
    function() return 0 end
  Language = {wordConfigName = "BaseWord_cn"}
  LoginData.GetCurServerTime = function() return 1796690000 end
  UILayer = {NetCheck = 1}
  UIMgr.HideWindow = noop
  WinResConfig = {NetCheckWindow = {name = "NetCheck"}, FormationWindow = {name = "FormationWindow"}}
  RED_DOT_DATA_TYPE = {WORLD_BOSS = "boss", SCHEDULE = "schedule"}
  RedDotMgr.UpdateNode = noop
  Assets = {GetFullVersion = function() return "2.0.0" end}
  BattleData = {ClearCachedChallengeStageRsp = noop}
  local opened, initialized, initializations = {}, nil, 0
  function OpenWindow(name, _, params) opened[name] = params or true end
  BattleMgr = {InitBattle = function(data)
    initialized, initializations = data, initializations + 1
  end}
  LoginMgr.ReturnToLogin = noop
  local waiter = require("MsgWaiter")
  WorldBossData = require("WorldBossData")
  WorldBossService = require("WorldBossService")
  WorldBossMgr = require("WorldBossMgr")
  dofile(source .. "ScheduleData.lua")
  dofile(source .. "ScheduleService.lua")
  dofile(source .. "FormationData.lua")
  dofile(source .. "FormationMgr.lua")
  dofile(source .. "FormationService.lua")
  dofile(source .. "BattleService.lua")

  local offline = require("OfflineBootstrap")
  local store = offline.store
  local current = store.load()
  current.actor.uin = uin
  current.cardList = {{cardId = 10000101, cardUid = cardUid, uin = uin, level = 1, quality = 0, grade = 0,
    fashionId = 20000101, skill2Level = {}}}
  current.worldBoss = {schedule = {phase = 6, seasonId = 6, state = 4}}
  current.featureSchedule = {worldBoss = current.worldBoss}
  store.save(current)
  local original = store.revision()
  WorldBossService.GetWorldBossScheduleReq(function()
    WorldBossService.GetWorldBossScheduleReq(function() opened.bothSchedules = true end)
  end)
  WorldBossService.GetWorldBossAllInfoReq(function(msg) opened.info = msg end)
  ScheduleService.GetFeatureScheduleReq(function(msg) opened.schedule = msg end)
  for _ = 1, 8 do flush() end
  eq(opened.bothSchedules, true, "original chained 3001 callbacks ran")
  eq(WorldBossData.GetScheduleInfo().phase, 1, "selected frozen row")
  eq(opened.info.Info.uin, uin, "required capitalized Info retains int64 identity")
  eq(binary.encode("GetWorldBossAllInfoRsp", opened.info),
    binary.encode("GetWorldBossAllInfoRsp", opened.schedule.worldBoss), "3002 and 1510 share projection")
  eq(store.revision(), original, "reads do not write profile")

  FormationService.GetStagePrepareInfoReq(34, 50720001, function(msg) opened.formation = msg end)
  flush()
  eq(opened.formation.info.uid, 34, "independent original formation storage")
  eq(next(opened.formation.info.cardUid2Pos), nil, "empty formation is editable")
  local prepared = {sceneType = 34, stageId = 50720001, cardUid2Pos = {[cardUid] = 604}, leaderCardId = 10000101}
  BattleService.PrepareBattleReq(prepared)
  for _ = 1, 4 do flush() end
  eq(initializations, 1, "original 1901 enters live battle")
  eq(initialized.initData.extData, "50700001", "original battle phase is the config row")
  eq(initialized.initData.actorRight.monsterGroupId, 50281201, "frozen right side expanded by original")
  eq(initialized.initData.actorLeft.unitList[1].uid, cardUid, "original battle start retains exact int64")
  eq(initialized.initData.limitFrame, 5400, "original limit")
  eq(#initialized.initData.randomSeeds, 4096, "original seed consumption length")
  eq(#waiter.waitMsgTable, 0, "all original waiters released without a premature 1503")
  print("OFFLINE_WORLD_BOSS_" .. case:upper() .. "_OK")
end
