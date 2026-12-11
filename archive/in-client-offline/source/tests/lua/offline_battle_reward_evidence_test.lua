return function(root, case, diskDirectory, responses, eq)
  local source = root .. "/outputs/game-source-134405/"
  package.path = source .. "?.lua;" .. package.path
  Json = dofile(source .. "Json.lua")
  TableData = require("TableData")
  Proto = dofile(source .. "Proto.lua")
  COMMON_ITEM_ID = {ENERGY = 21000004}
  FEATURE_ENUM = {BATTLE_FINISH_WINDOW = 1}
  EnterClampUtil = {WhetherToEnter = function() return true end}
  T = tostring
  Assets = {GetFullVersion = function() return "test" end}
  ActorData.GetLevel = function() return 1 end
  ActorData.GetExp = function() return 0 end
  ActorData.UpdateActorInfo = function() end
  CardData.CalculatorCardAttr = function() return {[40000102] = 1000} end
  local starts, finishes, adventureChanges, broadcasts = 0, 0, 0, 0
  BattleMgr = {
    InitBattle = function() starts = starts + 1 end,
    OpenFinishWindow = function() finishes = finishes + 1 end,
  }
  AdventureMgr = {
    SaveDailyStageNew = function() adventureChanges = adventureChanges + 1 end,
    UpdateChallengeStageData = function() adventureChanges = adventureChanges + 1 end,
  }
  AbyssExploreMsgEnum = {BATTLE_START = "battle-start"}
  AbyssExploreMgr = {Dispatch = function() adventureChanges = adventureChanges + 1 end}
  UIMgr.SendBroadcastMessage = function() broadcasts = broadcasts + 1 end
  WinResConfig = {NetCheckWindow = {name = "NetCheck"}}
  UILayer = {NetCheck = 1}
  local waiting = false
  OpenWindow = function(name)
    eq(name, "NetCheck", "original waiter opens its own window")
    waiting = true
  end
  UIMgr.IsWindowOpen = function(_, name) return name == "NetCheck" and waiting end
  UIMgr.HideWindow = function(_, name)
    eq(name, "NetCheck", "original waiter hides its own window")
    waiting = false
  end
  PrintTable, printError, printWarning = function() end, function() end, function() end
  local scheduled = {}
  LeanTween.delayedCall = function(delay, callback)
    table.insert(scheduled, {delay = delay, callback = callback, order = #scheduled + 1})
  end
  local function flush()
    local pending = scheduled
    scheduled = {}
    table.sort(pending, function(a, b)
      if a.delay == b.delay then return a.order < b.order end
      return a.delay < b.delay
    end)
    for _, entry in ipairs(pending) do entry.callback() end
  end
  Application = CS.UnityEngine.Application
  CS.LuaSocketManager = {Singleton = {
    InitLua = function() end,
    Send = function() error("local requests must not use the original socket") end,
  }}
  local disk = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(diskDirectory)
  CS.System = {IO = disk}
  local slot = case == "alternate-slot" and "research-battle" or "default"
  if slot ~= "default" then
    local open = io.open
    io.open = function(path, mode)
      if path == "/mem/StarfallOffline/profile-slot.txt" and mode == "rb" then
        return {read = function() return slot end, close = function() end}
      end
      return open(path, mode)
    end
  end
  for name in pairs(package.preload) do
    if name:match("^Offline") and name ~= "OfflineMail" then package.preload[name] = nil end
  end
  package.preload.MsgWaiter = nil
  local hostTime = os.time
  local now = hostTime()
  os.time = function(date) return date and hostTime(date) or now end
  require("Protoc").load = function() return true end
  Net = dofile(source .. "Net.lua")
  local originalDispatch = Net.LuaMsgDispatcher
  Net.LuaMsgDispatcher = function(command, envelope)
    table.insert(responses, envelope)
    originalDispatch(command, envelope)
  end
  local waiter = require("MsgWaiter")
  dofile(source .. "BattleData.lua")
  dofile(source .. "FormationMgr.lua")
  dofile(source .. "BattleService.lua")
  local offline = require("OfflineBootstrap")
  local store = offline.store
  local Profile = require("OfflineProfile")
  local profile = store.load()
  local function count(id)
    local total = 0
    for _, item in ipairs(store.load().items) do
      if item.itemId == id then total = total + item.count end
    end
    return total
  end

  local function response(code)
    flush()
    eq(#waiter.waitMsgTable, 0, "original waiter consumes the response")
    eq(waiting, false, "original wait window closed")
    local envelope = assert(responses[#responses], "did not receive response")
    local actual = envelope.head.retCode
    if actual ~= code then
      local body = envelope.body
      local latestError = offline.handlerErrors and offline.handlerErrors[#offline.handlerErrors]
      error(("%s expected %d, got %d; energy=%d, revision=%d, first/normal/activity=%d/%d/%d; %s"):format(
        case, code, actual, count(21000004), store.revision(),
        #(body.FirstItemDrops or {}), #(body.itemDrops or {}), #(body.activityDrops or {}),
        latestError and latestError.error or ""))
    end
    return envelope.body
  end

  local function prepare(stageId, sceneType)
    BattleService.PrepareBattleReq({stageId = stageId, sceneType = sceneType})
    eq(#waiter.waitMsgTable, 1, "original sender waits for prepare")
    eq(waiter.waitMsgTable[1].errorCallback, nil, "non-arena sender has no specialized error callback")
    eq(waiting, true, "original prepare displays the wait window")
  end

  local callbacks, errorCode = 0, nil
  local function challenge(stageId, sceneType, seqId, win, abort)
    BattleService.ChallengeStageReq({stageId = stageId, sceneType = sceneType, seqId = seqId,
      win = win, abort = abort, battleData = {killMobCount = 3}},
      function() callbacks = callbacks + 1 end, function(code) errorCode = code end)
  end

  local mainline, resource = 50110102, 50130101
  local stageId = case == "normal-prepare" and 50151001 or resource
  local stage = assert(TableData.GetConfig(stageId, "BaseStage"))
  local normalGroup, activityGroup = stage.drop_reward[1], stage.drop_reward_activity and stage.drop_reward_activity[1]
  if case == "normal-prepare" then
    eq(normalGroup, 22051001)
    eq(activityGroup, nil)
  else
    eq(normalGroup, 22030101)
    eq(activityGroup, 22130101)
  end
  local cost = tonumber(stage.cost[1]:match("^1:21000004:(%d+)$"))
  local seedEnergy = (case == "legal" or case == "insufficient") and 4 or cost + 5
  profile.items = {{itemId = 21000004, count = seedEnergy, uin = profile.actor.uin, itemUid = 1, expireStamp = 0}}
  profile.itemsDirty = true
  local recoverRate = TableData.GetConfig(70010002, "BaseFixed").int_value
  profile.energyState = {lastSettleStamp = now - recoverRate, nextRecoverStamp = now, recoverDoneStamp = 0}
  if case == "insufficient" then profile.energyState.nextRecoverStamp = now + recoverRate end
  if case == "activity-prepare" then
    local originalGet = TableData.GetConfig
    local activityOnly = {}
    for key, value in pairs(stage) do activityOnly[key] = value end
    -- The frozen table has no activity-only stage. Keep the real activity reference and all other fields.
    activityOnly.drop_reward = nil
    TableData.GetConfig = function(id, name, ...)
      if id == resource and name == "BaseStage" then return activityOnly end
      return originalGet(id, name, ...)
    end
  end

  local seqId = 71
  local legacyResult = {stageId = resource, sceneType = stage.chapter_type, win = true,
    itemDrops = {}, activityDrops = {}, FirstItemDrops = {{tupleType = 1, itemId = 21000002, count = 1}},
    info = {stageId = resource, challengeCount = 6}}
  local legacyPrepare = {initData = {stageId = resource, sceneType = stage.chapter_type, seqId = seqId}}
  if case == "result-replay" then
    profile.battleResults[tostring(seqId)] = legacyResult
    profile.processed_battles[tostring(seqId)] = {settled_at = now - 30}
  elseif case == "processed-replay" then
    profile.processed_battles[tostring(seqId)] = {settled_at = now - 30, result = legacyResult}
  elseif case == "prepare-replay" then
    offline.battle.prepareResponses[Net.msgSequence] = legacyPrepare
    profile.battlePrepares[tostring(seqId)] = legacyPrepare
  elseif case == "old-prepared-challenge" then
    profile.battlePrepares[tostring(seqId)] = legacyPrepare
  elseif case == "mismatched-prepare" then
    profile.battlePrepares[tostring(seqId)] = {initData = {stageId = mainline, sceneType = 1, seqId = seqId}}
  end
  store.save(profile)
  if case == "result-replay" or case == "processed-replay" then
    -- Check the persisted representation through a fresh reader.
    local cold = Profile.new_store(slot).load()
    local entry = case == "result-replay" and cold.battleResults[tostring(seqId)]
      or cold.processed_battles[tostring(seqId)].result
    eq(entry.info.challengeCount, 6, "pre-existing receipt is on disk")
  end
  local otherSlot = slot == "default" and "other-battle-slot" or "default"
  local other = Profile.new_store(otherSlot)
  other.save({actor = {uin = 7002}, items = {}})
  other.save({actor = {uin = 7002}, items = {}, nextBattleSeqId = 47})
  local primary = "/mem/StarfallOffline/" .. slot .. "/profile.json"
  local alternate = "/mem/StarfallOffline/" .. otherSlot .. "/profile.json"
  local paths = {primary, primary .. ".bak", alternate, alternate .. ".bak"}
  local before = {}
  for index, path in ipairs(paths) do before[index] = disk.File.ReadAllText(path) end
  local revision = store.revision()
  local settlements = 0
  local settle = store.settle_battle
  store.settle_battle = function(...)
    settlements = settlements + 1
    return settle(...)
  end
  local taskEvents = {}
  local recordEvent = offline.tasks.record_event
  offline.tasks.record_event = function(...)
    table.insert(taskEvents, {...})
    return recordEvent(...)
  end
  local function unchanged()
    for index, path in ipairs(paths) do eq(disk.File.ReadAllText(path) == before[index], true, path .. " bytes") end
    eq(store.revision(), revision, "active revision")
    eq(Profile.new_store(slot).revision(), revision, "cold revision")
    eq(other.revision(), 2, "different slot revision")
    eq(count(21000004), seedEnergy, "energy count")
    eq(count(21000002), 0, "resource first-pass item count")
    eq(count(21000003), 0, "ordinary preview item count")
    eq(settlements, 0, "settlement transaction not entered")
    eq(ActorData.itemSyncs, nil, "no successful inventory synchronization")
    eq(broadcasts, 0, "no inventory notification")
    eq(#taskEvents, 0, "no task event")
    eq(offline.progressErrors, nil, "no failed progress calls")
  end

  if case == "legal" then
    local row = TableData.GetConfig(mainline, "BaseStage")
    eq(row.cost[1], "1:21000004:5")
    eq(row.drop_reward, nil)
    eq(row.drop_reward_activity, nil)
    prepare(mainline, 1)
    local init = response(0).initData
    eq(starts, 1, "original success listener starts the battle")
    eq(count(21000004), 0, "due point is recovered before 5-point cost")
    local after = store.load()
    eq(after.nextBattleSeqId, init.seqId + 1)
    eq(after.battlePrepares[tostring(init.seqId)].initData.stageId, mainline)
    eq(after.progressEvents["PrepareBattleReq:" .. offline.transactionSession .. ":1"], true)
    eq(#taskEvents, 1)
    eq(taskEvents[1][1], 400)
    eq(taskEvents[1][2], 21000004)
    eq(taskEvents[1][3], 5)
    challenge(mainline, 1, init.seqId, true, false)
    local result = response(0)
    eq(result.firstPass, true)
    eq(#result.itemDrops, 0)
    eq(#result.activityDrops, 0)
    eq(result.FirstItemDrops[1].itemId, 21000001)
    eq(result.FirstItemDrops[1].count, 200)
    eq(count(21000001), 200, "configured first-pass reward")
    eq(finishes, 1, "original success listener opens the results")
    eq(callbacks, 1, "original success callback")
    eq(store.load().battleResults[tostring(init.seqId)].info.challengeCount, 1)
  elseif case == "insufficient" then
    prepare(mainline, 1)
    response(-1)
    assert(offline.handlerErrors[1].error:find("材料不足：21000004", 1, true))
    eq(starts, 0)
    unchanged()
  elseif case == "result-replay" or case == "processed-replay" then
    challenge(resource, stage.chapter_type, seqId, true, false)
    local old = response(0)
    eq(old.info.challengeCount, 6)
    eq(old.FirstItemDrops[1].count, 1)
    eq(#old.itemDrops, 0)
    eq(#old.activityDrops, 0)
    eq(finishes, 1, "original results consumer replays the old success")
    eq(callbacks, 1)
    unchanged()
  elseif case == "prepare-replay" then
    prepare(resource, stage.chapter_type)
    eq(response(0).initData.seqId, seqId, "in-memory prepare response wins")
    eq(starts, 1)
    unchanged()
  elseif case == "wrong-scene" then
    prepare(resource, 1)
    response(-1)
    challenge(resource, 1, seqId, true, false)
    response(-1)
    for _, problem in ipairs(offline.handlerErrors) do
      assert(problem.error:find("关卡不属于请求场景", 1, true), problem.error)
    end
    eq(starts, 0)
    eq(finishes, 0)
    eq(callbacks, 0)
  elseif case == "mismatched-prepare" then
    challenge(resource, stage.chapter_type, seqId, true, false)
    response(-1)
    assert(offline.handlerErrors[1].error:find("战斗结算与备战不一致", 1, true))
    eq(finishes, 0)
    eq(callbacks, 0)
  else
    local preparing = case:match("%-prepare$") or case == "alternate-slot"
    if preparing then
      prepare(stageId, stage.chapter_type)
    else
      challenge(resource, stage.chapter_type, seqId, case ~= "direct-loss", case == "direct-abort")
    end
    response(-1000)
    local group = case == "activity-prepare" and activityGroup or normalGroup
    local detail = FloatTipsUtil.lastText
    assert(detail:find(tostring(group), 1, true) and detail:find("分配表", 1, true), detail)
    eq(starts, 0, "no battle opened")
    eq(finishes, 0, "no results window opened")
    eq(adventureChanges, 0, "no successful adventure listener")
    eq(callbacks, 0, "no success callback")
    if not preparing then eq(errorCode, -1000, "original error callback") end
    unchanged()
  end
  print("OFFLINE_BATTLE_REWARD_EVIDENCE_OK " .. case)
end
