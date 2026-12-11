return function(root, case, directory, responses, eq)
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
  ActorService = {DealNothing = function() end}

  local successful = {}
  local function record(key)
    successful[key] = (successful[key] or 0) + 1
  end
  BattleMgr = {InitBattle = function() record("battle") end, OpenFinishWindow = function() record("result") end}
  BattleShow = {ChangeBattleWave = function() record("next wave") end}
  FormationData = {
    SaveBattleTeamState = function() record("team") end,
    SaveStagePrepareInfo = function() record("formation") end,
  }
  AdventureMgr = {SaveDailyStageNew = function() record("adventure") end}
  ExpeditionMgr = {
    IsClearedThisTime = function() return true end,
    OnBattleComplete = function() record("expedition result") end,
  }
  GetItemTips = {Show = function() record("reward") end}
  UIMgr.SendWindowMessage = function() record("window message") end
  UIMgr.SendBroadcastMessage = function() record("inventory") end
  WinResConfig = {NetCheckWindow = {name = "NetCheck"},
    ExpeditionWindow = {name = "Expedition", package = "Expedition", comName = "ExpeditionWindow"},
    ExpeditionRewardWindow = {name = "Reward"}, BattleUIWindow = {name = "BattleUI"}}
  WindowMsgEnum.ExpeditionWindow = {INIT_INFO = 1}
  WindowMsgEnum.ExpeditionRewardWindow = {REFRESH_REWARDS_INFO = 1}
  WindowMsgEnum.BattleUIWindow = {E_MSG_CHANGE_WAVE = 1}
  UILayer = {NetCheck = 1}
  local waiting = false
  local expeditionName = WinResConfig.ExpeditionWindow.name
  local expeditionWindow, topWindow = nil, "Home"
  OpenWindow = function(name)
    eq(name, "NetCheck", "original waiter opens its window")
    waiting = true
  end
  UIMgr.IsWindowOpen = function(_, name)
    if name == "NetCheck" then return waiting end
    return name == expeditionName and expeditionWindow ~= nil
  end
  UIMgr.GetTopWindow = function() return waiting and "NetCheck" or topWindow end
  UIMgr.GetWindow = function(_, name)
    if name == expeditionName then return expeditionWindow end
  end
  UIMgr.HideWindow = function(_, name)
    eq(name, "NetCheck", "original waiter hides its window")
    waiting = false
  end
  PrintTable, printError, printWarning = function() end, function() end, function() end
  local scheduled = {}
  LeanTween.delayedCall = function(delay, callback)
    table.insert(scheduled, {delay = delay, callback = callback, order = #scheduled + 1})
  end
  local function flush()
    while #scheduled > 0 do
      local pending = scheduled
      scheduled = {}
      table.sort(pending, function(a, b)
        if a.delay == b.delay then return a.order < b.order end
        return a.delay < b.delay
      end)
      for _, event in ipairs(pending) do event.callback() end
    end
  end
  Application = CS.UnityEngine.Application
  CS.LuaSocketManager = {Singleton = {
    InitLua = function() end,
    Send = function() error("offline requests must not use a socket") end,
  }}
  local disk = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(directory)
  CS.System = {IO = disk}
  local slot = (case == "restart" or case == "unverified-snapshot") and "research-expedition" or "default"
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
  local now = hostTime({year = 2026, month = 12, day = 8, hour = 10})
  os.time = function(date) return date and hostTime(date) or now end
  require("Protoc").load = function() return true end
  Net = dofile(source .. "Net.lua")
  local dispatch = Net.LuaMsgDispatcher
  local dispatched = 0
  Net.LuaMsgDispatcher = function(command, envelope)
    table.insert(responses, envelope)
    dispatch(command, envelope)
    dispatched = dispatched + 1
  end
  local waiter = require("MsgWaiter")
  dofile(source .. "BattleData.lua")
  dofile(source .. "FormationMgr.lua")
  dofile(source .. "FormationService.lua")
  dofile(source .. "BattleService.lua")
  ExpeditionData = dofile(source .. "ExpeditionData.lua")
  local expeditionService = dofile(source .. "ExpeditionService.lua")
  ExpeditionService = expeditionService
  expeditionService.Init()

  local mainline, seqId, chapterId = 50110102, 5, 50900101
  local stage = TableData.GetConfig(mainline, "BaseStage")
  local function injectedConfigCount()
    local count = 0
    for id = 50900101, 50900104 do
      if TableData.GetConfig(id, "BaseChapter", true) then count = count + 1 end
    end
    for _, row in pairs(TableData.GetTable("BaseStage")) do
      if type(row) == "table" and row.expedition_map_list then count = count + 1 end
    end
    if TableData.GetConfig(76900001, "BaseManorEvent", true) then count = count + 1 end
    if TableData.GetConfig(75900001, "BaseManorGrid", true) then count = count + 1 end
    return count
  end
  local configCount = injectedConfigCount()
  local tryFormation = FormationMgr.TryOpenFormationWindow
  local cleared = ExpeditionMgr.IsClearedThisTime
  local Profile = require("OfflineProfile")
  local formations = {
    {index = 1, cardUid2Pos = {[99002] = 101}, leaderCardId = 10000227},
    {index = 2, cardUid2Pos = {[99001] = 102}, leaderCardId = 10000117},
  }
  local originalWave = {stageId = mainline, sceneType = 6, seqId = seqId, specialBattleIndex = 1, mapId = 10408}
  local nextWave = {stageId = mainline, sceneType = 6, seqId = seqId, specialBattleIndex = 2, mapId = 10603}
  local firstPrepare = {initData = originalWave, initMd5 = ""}
  local nextPrepare = {initData = nextWave, initMd5 = ""}
  local firstKey, finalKey = "expedition:5:1", "expedition:5:2"
  local function fields(profile)
    return {
      profile.expedition, profile.expeditionPrepare, profile.expeditionRuns,
      profile.expeditionResults, profile.processed_transactions[firstKey], profile.processed_transactions[finalKey],
      profile.battlePrepares[tostring(seqId)],
    }
  end
  local function seedLegacy(profile, completed)
    profile.expedition = {localSimulation = true, cycle = 3, nextRefreshStamp = now - 86400,
      curStage = completed and 50110104 or mainline, rewards = {24010001},
      chapters = {{chapterId = chapterId, unlockStamp = now - 55, buffID = 46201101}},
      records = completed and {{stageId = mainline, challenged = {1, 2}, battleUid = {seqId}}} or {},
      highPassStar = completed and 2 or 0,
    }
    profile.expeditionPrepare = {[mainline] = {{index = 1, cardUid2Pos = {[99001] = 101}}}}
    profile.expeditionRuns = {[tostring(seqId)] = {seqId = seqId, stageId = mainline,
      specialArray = formations, waves = {firstPrepare, nextPrepare}}}
    profile.battlePrepares[tostring(seqId)] = nextPrepare
    local first = {stageId = mainline, sceneType = 6, win = true, nextInitData = nextWave,
      FirstItemDrops = {}, itemDrops = {}, activityDrops = {}, battleData = {initData = originalWave}}
    local final = {stageId = mainline, sceneType = 6, win = true, currentChapter = chapterId, firstPass = true,
      FirstItemDrops = {}, itemDrops = {}, activityDrops = {}, battleData = {initData = nextWave},
      info = {stageId = mainline, chapterId = chapterId, sceneType = 6, challengeCount = 1}}
    profile.expeditionResults = {[firstKey] = first}
    profile.processed_transactions[firstKey] = {settled_at = now - 30, result = first}
    if completed then
      profile.expeditionResults[finalKey] = final
      profile.processed_transactions[finalKey] = {settled_at = now - 20, result = final}
    end
  end
  local function assertSame(actual, expected, field)
    if type(expected) ~= "table" then
      eq(actual, expected, field)
      return
    end
    eq(type(actual), "table", field)
    for key, value in pairs(expected) do assertSame(actual[key], value, field .. "." .. tostring(key)) end
    for key in pairs(actual) do
      assert(expected[key] ~= nil, field .. " acquired " .. tostring(key))
    end
  end
  local function assertConfigUntouched()
    eq(injectedConfigCount(), configCount, "no chapter, stage, wave, or manor config was injected")
    eq(TableData.GetConfig(mainline, "BaseStage"), stage, "mainline row unchanged")
    eq(stage.chapter_type, 1, "mainline scene remains real")
    eq(stage.expedition_map_list, nil, "ordinary stage never gets a wave map")
    eq(FormationMgr.TryOpenFormationWindow, tryFormation, "formation manager untouched")
    eq(ExpeditionMgr.IsClearedThisTime, cleared, "original completion hook untouched")
  end

  local other = Profile.new_store(slot == "default" and "research-expedition" or "default")
  local otherProfile = {actor = {uin = 7002}, items = {}, battlePrepares = {}, processed_transactions = {}}
  seedLegacy(otherProfile, true)
  other.save(otherProfile)
  other.save(otherProfile)
  local offline = require("OfflineBootstrap")
  local store = offline.store
  local profile = store.load()
  if case == "startup" then
    for _, key in ipairs({"expedition", "expeditionPrepare", "expeditionRuns", "expeditionResults"}) do
      eq(profile[key], nil, "new profile does not generate " .. key)
    end
    assertConfigUntouched()
    print("OFFLINE_EXPEDITION_BOUNDARY_OK " .. case)
    return
  end
  profile.items = {{itemId = 21000004, count = 30, uin = profile.actor.uin, itemUid = 1, expireStamp = 0},
    {itemId = 21000001, count = 987, uin = profile.actor.uin, itemUid = 2, expireStamp = 0}}
  profile.cardList = {
    {uin = profile.actor.uin, cardUid = 99001, cardId = 10000117, level = 10, quality = 0, grade = 0},
    {uin = profile.actor.uin, cardUid = 99002, cardId = 10000227, level = 10, quality = 0, grade = 0},
  }
  profile.actor.exp = 65
  profile.itemsDirty = true
  profile.processed_transactions = profile.processed_transactions or {}
  if case == "first-receipt" or case == "final-receipt" or case == "restart" then
    seedLegacy(profile, true)
  elseif case == "new-challenge" then
    seedLegacy(profile, false)
    profile.expeditionResults[firstKey] = nil
    profile.processed_transactions[firstKey] = nil
    profile.battlePrepares[tostring(seqId)] = firstPrepare
    profile.expeditionRuns[tostring(seqId)].waves[2] = nil
  elseif case == "unverified-snapshot" then
    profile.expedition = {curStage = 50002001, nextRefreshStamp = now + 1000,
      chapters = {{chapterId = 50002001}}, records = {}, rewards = {}}
  end
  store.save(profile)

  if case == "restart" or case == "unverified-snapshot" then
    local savedFields = fields(Profile.new_store(slot).load())
    local ok, restarted = pcall(dofile, root .. "/patches/lua/OfflineBootstrap.lua")
    assert(ok, "existing profile cold start failed: " .. tostring(restarted))
    offline, store = restarted, restarted.store
    assertSame(fields(store.load()), savedFields, "boot preserves old expedition data")
  end

  profile = store.load()
  local recoverRate = TableData.GetConfig(70010002, "BaseFixed").int_value
  profile.energyState = {lastSettleStamp = now - recoverRate, nextRecoverStamp = now, recoverDoneStamp = 0}
  store.save(profile)
  now = now + 86400 + 1
  eq(store.load().energyState.nextRecoverStamp < now, true, "energy is overdue after crossing a calendar day")
  local primary = "/mem/StarfallOffline/" .. slot .. "/profile.json"
  local alternateSlot = slot == "default" and "research-expedition" or "default"
  local alternate = "/mem/StarfallOffline/" .. alternateSlot .. "/profile.json"
  local paths = {primary, primary .. ".bak", alternate, alternate .. ".bak"}
  local before = {}
  for index, path in ipairs(paths) do before[index] = disk.File.ReadAllText(path) end
  local revision = store.revision()
  local beforeFields = fields(Profile.new_store(slot).load())
  local writes = 0
  local write = disk.File.WriteAllText
  disk.File.WriteAllText = function(...)
    writes = writes + 1
    return write(...)
  end
  local settlementCalls = 0
  for _, method in ipairs({"settle_once", "settle_battle"}) do
    local settle = store[method]
    store[method] = function(...)
      settlementCalls = settlementCalls + 1
      return settle(...)
    end
  end

  local errors, errorCode = 0, nil
  local function errorCallback(code)
    errors = errors + 1
    errorCode = code
  end
  local function challenge(wave)
    BattleService.ChallengeStageReq({stageId = mainline, sceneType = 6, seqId = seqId,
      win = true, abort = false, battleData = {initData = wave}},
      function() record("callback") end, errorCallback)
  end
  local requests = {
    info = function() expeditionService.GetExpeditionInfoReq(function() record("callback") end) end,
    formation = function()
      FormationService.GetStagePrepareInfoReq(6, mainline, function() record("callback") end,
        {errorCallback = errorCallback})
    end,
    prepare = function()
      BattleService.PrepareBattleReq({stageId = mainline, sceneType = 6, specialArray = formations})
    end,
    ["new-challenge"] = function() challenge(originalWave) end,
    ["first-receipt"] = function() challenge(originalWave) end,
    ["final-receipt"] = function() challenge(nextWave) end,
    reward = function() expeditionService.GetExpeditionRewardReq(24010001) end,
  }
  local windowCase = case:match("^window") ~= nil
  local rewardCase = case == "reward" or case == "window-reward"
  local request = requests[case] or requests.info
  local window, bridge, closeCount, warningAfterClose
  if windowCase then
    window = dofile(source .. "ExpeditionWindow.lua")
    -- The visual tree is native; exercise the original window lifecycle and request sender.
    GetExpedition_ExpeditionWindowUis = function() return {} end
    SoundUtil = {PlayMusic = function() end}
    bridge = {SetViewAsync = function(_, packageName, componentName, ready)
      eq(packageName, "Expedition", "original view package")
      eq(componentName, "ExpeditionWindow", "original view component")
      ready({Center = function() end})
    end}
    closeCount = 0
    UIMgr.CloseWindow = function(_, name)
      eq(name, expeditionName, "close only the owned expedition window")
      eq(waiting, false, "original waiter has already hidden the waiting layer")
      eq(dispatched, #responses, "original dispatcher returned before closing")
      closeCount = closeCount + 1
      window.OnClose()
      expeditionWindow, topWindow = nil, "Home"
    end
    local showWarning = FloatTipsUtil.ShowWarnTips
    FloatTipsUtil.ShowWarnTips = function(text)
      if text and text:find("原远征", 1, true) then warningAfterClose = closeCount end
      showWarning(text)
    end
    if rewardCase then
      request = requests.reward
    elseif case ~= "window-background" then
      request = function() window.OnInit(bridge) end
    end
  end
  local warning = rewardCase and "奖品" or "原远征"
  local expectsErrorCallback = case == "formation" or case == "new-challenge" or
    case == "first-receipt" or case == "final-receipt"
  for attempt = 1, 2 do
    local previousResponseCount = #responses
    local owner
    if windowCase then
      owner = {}
      expeditionWindow = owner
      topWindow = case == "window-background" and "Other" or expeditionName
    end
    request()
    eq(#waiter.waitMsgTable, 1, "original sender registers pending request")
    eq(waiting, true, "original wait window opens")
    if case == "window-replaced" then
      expeditionWindow = {}
      owner = expeditionWindow
    elseif case == "window-covered" then
      topWindow = "Other"
    elseif case == "window-closed" then
      window.OnClose()
      expeditionWindow, topWindow, owner = nil, "Home", nil
    elseif case == "window-background" then
      topWindow = expeditionName
    end
    flush()
    eq(#waiter.waitMsgTable, 0, "original waiter consumes the rejection")
    eq(waiting, false, "original wait window closes")
    eq(#responses, previousResponseCount + 1, "one response and no success notifications")
    local response = assert(responses[#responses])
    eq(response.head.retCode, -1000, ("%s is explicitly unavailable (would start=%s, would change wave=%s, writes=%d)"):format(
      case, tostring(successful.battle), tostring(successful["next wave"]), writes))
    eq(next(response.body), nil, "failure has no success payload or nextInitData")
    local detail = FloatTipsUtil.lastText or ""
    assert(detail:find(warning, 1, true), "missing evidence warning: " .. detail)
    if case == "window" then
      eq(closeCount, attempt, "the refused foreground window closes once per opening")
      eq(expeditionWindow, nil, "the rejected blank window is closed")
      eq(topWindow, "Home", "closing the window reveals its native predecessor")
      eq(warningAfterClose, closeCount, "the evidence warning follows original dispatch and close")
    elseif windowCase then
      eq(closeCount, 0, "unowned, closed, covered, or reward windows are untouched")
      eq(expeditionWindow, owner, "retain the current window instance")
    end
    if case == "first-receipt" or case == "final-receipt" then
      assert(detail:find("旧实验", 1, true), "legacy receipt warning: " .. detail)
    end
    assert(utf8.len(detail) <= 18, "brief original float warning")
    if expectsErrorCallback then
      eq(errors, attempt, "original error callback ran")
      eq(errorCode, -1000, "original error code")
    end
    eq(next(successful), nil, "original success consumers never run")
    eq(ExpeditionData.GetData(), nil, "original expedition cache remains empty")
    eq(offline.handlerErrors, nil, "no generic handler failure")
    eq(#offline.unimplemented, 0, "no generic missing-handler rejection")
    eq(ActorData.itemSyncs, nil, "no inventory cache sync")
    eq(writes, 0, "no profile writes")
    eq(settlementCalls, 0, "no settlement transaction")
    for index, path in ipairs(paths) do
      eq(disk.File.ReadAllText(path) == before[index], true, path .. " bytes")
    end
    eq(store.revision(), revision, "active revision")
    local cold = Profile.new_store(slot)
    eq(cold.revision(), revision, "fresh store revision")
    assertSame(fields(cold.load()), beforeFields, "old state and receipts survive verbatim")
    assertConfigUntouched()
  end
  if case == "formation" then
    FormationService.GetStagePrepareInfoReq(1, mainline, function() record("callback") end)
    flush()
    eq(responses[#responses].head.retCode, 0, "the shared mainline formation still succeeds")
    eq(responses[#responses].body.info.stageId, mainline, "original mainline formation stage")
    eq(successful.team, 1, "the original listener saves mainline team state")
    eq(successful.formation, 1, "the original listener saves mainline formation")
    eq(successful.callback, 1, "the original callback consumes the successful mainline formation")
  end
  print("OFFLINE_EXPEDITION_BOUNDARY_OK " .. case)
end
