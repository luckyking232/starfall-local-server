return function(h)
  local case, eq, noop = h.case, h.eq, h.noop
  local ACTIVITY, GAME, FIRST_TASK = 70060501, 70441001, 70460101
  local MAIN, GAME_WINDOW, COUNTDOWN, ENDTIPS, SUBMIT, TASKS, RECORDS =
    "ActivityMiniGameMainWindow", "ActivityMiniGameWindow", "ActivityMiniGameCountdownWindow",
    "ActivityMiniGameEndTipsWindow", "ActivityMiniGameSubmitWindow", "ActivityMiniGameTaskWindow",
    "ActivityMiniGameRecordWindow"
  local status = ProtoEnum.TASK_STATE
  local windows = {MAIN, GAME_WINDOW, COUNTDOWN, ENDTIPS, SUBMIT, TASKS, RECORDS}
  for _, name in ipairs(windows) do WinResConfig[name] = {name = name, package = "test", comName = name} end
  WindowMsgEnum.Activity1_MiniGame = {START_GAME = 20, RESET = 21, REFRESH_MINIGAME_INFO = 22, PAUSE = 23}
  RedDotMgr.RemoveNode = noop
  RedDotActivityDungeon.MiniGame1_DailyTaskRewardable = noop
  RedDotActivityDungeon.MiniGame1_TaskRewardable = noop
  local transition, sounds, removed = {}, {}, 0
  PlayUITrans = function(_, _, done) if done then transition[#transition + 1] = done end end
  PlayUITransAdaptDuration = noop
  SoundUtil.PlayUISfx = function(sound) sounds[#sounds + 1] = sound end
  ResourceManager.Instantiate = function(path)
    local prefab = assert(path:match("flower_00(%d)%.prefab"))
    return {flower = ({["1"] = 1, ["3"] = 2, ["2"] = 3})[prefab], animation = {}}
  end
  UIUtil.SetObjectToUI = function(object, holder) holder:SetNativeObject(object) end
  UIUtil.SetEffectToUI = function() return {IsNull = function() return false end} end
  LuaUtil.IsPlaying = function() return true end
  LuaUtil.PlayEffect, LuaUtil.PauseEffect = noop, noop
  SkeletonAnimationUtil = {
    GetSkeletonAnimation = function(object) return object.animation end,
    SetAnimation = function(_, _, animation, _, done)
      if animation == "out" then removed = removed + 1 end
      if done then done() end
    end,
  }
  local function finishTransition()
    local done = assert(table.remove(transition, 1), "original countdown/end animation is open")
    done()
  end
  local function menu(title)
    for _, row in ipairs(h.settingsPane.children) do
      if row.NameTxt.text == "本地历史模式" and row.TipsTxt.text == title then return row end
    end
    error("missing original settings entry for 本地历史模式 / " .. title)
  end
  local call = function(button) return button.onClick:Call() end
  local function enter()
    call(menu("花田采撷").AdaptBtn)
    h.flush()
  end
  local function view(window) return assert(h.panes[window], window).Main end
  local function refresh()
    local env = h.getUpvalue(require(MAIN).UpdateInfo, "_ENV")
    env.Activity1_MiniGameService.MiniGameInfoReq()
    h.flush()
    return env.Activity1_MiniGameData.GetMiniGameInfo()
  end
  local function ledger()
    local games = h.store.load().historicalMiniGames
    return games and games[tostring(ACTIVITY)] and games[tostring(ACTIVITY)][tostring(GAME)]
  end
  local function request(name, msg, seq)
    Net.Send(name, msg, nil, nil, seq)
    h.flush()
    return h.replies[#h.replies].head.retCode
  end
  local function start()
    call(view(MAIN).StartBtn)
    assert(h.panes[COUNTDOWN], "main uses the original countdown")
    finishTransition()
    assert(h.panes[GAME_WINDOW] and not h.panes[COUNTDOWN], "countdown closes before the original clock advances")
  end
  local function harvest(untilTime, noClicks)
    local controller = Activity1_MiniGameController
    local picked = {0, 0, 0}
    local wanted = {2, 1, 1}
    Time.deltaTime = 0.1
    local frames = 0
    while controller.GetElapseTime() < untilTime and not h.panes[ENDTIPS] do
      h.tick()
      frames = frames + 1
      assert(frames < 400, "original round clock stopped advancing")
      if not noClicks and controller.GetElapseTime() <= 30 then
        for i = 1, 9 do
          local dot = view(GAME_WINDOW).FlowerMap["Dot" .. i .. "Btn"]
          local object = dot.FlowerHolder.displayObject.wrapTarget
          if object and picked[object.flower] < wanted[object.flower] then
            picked[object.flower] = picked[object.flower] + 1
            call(dot)
            call(dot)
          end
        end
      end
    end
    return picked
  end
  local initial = h.snapshot()
  local function naturalRound()
    local firstSound = #sounds + 1
    start()
    local picked = harvest(30.01)
    eq(picked[1], 2, "two original type 1 flower clicks succeeded")
    eq(picked[2], 1, "one original type 2 flower click succeeded")
    eq(picked[3], 1, "one original type 3 flower click succeeded")
    assert(removed > 4, "original expiration and finish clear flowers without picking them")
    local gathers = 0
    for i = firstSound, #sounds do
      if sounds[i] == "event:/sfx/sfx_ui/ui_sys/ui_shouyi_gather" then gathers = gathers + 1 end
    end
    eq(gathers, 4, "original gather sound plays only for successful clicks")
    assert(h.panes[ENDTIPS] and not h.panes[SUBMIT], "natural finish waits for the original animation")
    finishTransition()
    assert(h.panes[SUBMIT] and not h.panes[ENDTIPS], "animation opens the original submit window")
  end
  local function submit()
    call(view(SUBMIT).CloseBtn)
    h.flush()
    assert(h.panes[MAIN] and not h.panes[GAME_WINDOW], "original submit returns to the original main window")
    return h.captured()
  end
  local function checkPlay(msg)
    eq(msg.activityId, ACTIVITY, "original activity ID")
    eq(msg.gameId, GAME, "original game ID")
    eq(msg.records.point, 75, "original calculated score")
    eq(msg.records.counts[1], 2, "original type 1 count")
    eq(msg.records.counts[2], 1, "original type 2 count")
    eq(msg.records.counts[3], 1, "original type 3 count")
    eq(msg.records.stamp, 0, "original initial stamp")
    eq(msg.playSec, 180, "original fixed playSec")
    eq(msg.extStat, nil, "original extension unassigned")
  end
  local function claimTask()
    call(view(MAIN).Botton.TaskBtn)
    local row = h.node()
    view(TASKS).TipsList.itemRenderer(0, row)
    call(row.Tips.GetBtn)
    h.flush()
    call(view(TASKS).ReturnBtn)
  end
  local function claimDaily()
    call(view(MAIN).Botton.TodayTask)
    h.flush()
  end
  local function count(id)
    for _, item in ipairs(h.store.load().items) do
      if item.itemId == id then return item.count end
    end
    return 0
  end
  local function finishedScope()
    local state = assert(ledger(), "original natural positive round must commit")
    eq(#state.records, 1, "one original record")
    eq(state.miniScore, 75, "cumulative score")
    eq(state.miniHighScore, 75, "high score")
    eq(state.miniDailyScore, 75, "daily score")
    eq(state.miniDailyNum, 1, "daily round count")
    eq(state.completedHarvests, 1, "one successful completion")
    local info = refresh()
    eq(info.taskList[1].taskId, FIRST_TASK, "original first task")
    eq(info.taskList[1].value, 1, "original first threshold reached")
    for i = 2, 12 do
      eq(info.taskList[i].state, status.NORMAL, "later threshold not reached")
      eq(info.taskList[i].value, 1, "actual harvest count")
    end
    assert(math.type(info.taskList[1].uid) == "integer" and info.taskList[1].uid > 0x20000000000000,
      "local original-task UID is a precise int64")
    return info
  end
  local function notice(needle)
    for _, line in ipairs(h.notices) do
      if line:find(needle, 1, true) then return true end
    end
    return false
  end

  if case == "install-retry" then
    ld("Activity1_MiniGame")
    local game, controller = require(GAME_WINDOW), Activity1_MiniGameController
    local original, originalInit, originalHandle = controller.Start, game.InitBtn, game.HandleMessage
    local originalEnv = h.getUpvalue(Activity1_MiniGameService.MiniGameInfoReq, "_ENV")
    controller.Start = nil
    enter()
    assert(not h.panes[MAIN] and game.InitBtn == originalInit, "required anchor gap leaves the original UI intact")
    controller.Start = original
    local setup, faults = debug.setupvalue, 0
    debug.setupvalue = function(fn, index, value)
      if fn == originalHandle and debug.getupvalue(fn, index) == "OnEnd" then
        faults = faults + 1
        error("persistent Mini1 install fault " .. faults)
      end
      return setup(fn, index, value)
    end
    enter()
    debug.setupvalue = setup
    eq(faults, 2, "installation attempts to undo the failing change")
    assert(not h.panes[MAIN] and game.InitBtn == originalInit, "persistent undo fault still restores other anchors")
    eq(h.getUpvalue(Activity1_MiniGameService.MiniGameInfoReq, "_ENV"), originalEnv, "service environment restored")
    enter()
    assert(h.panes[MAIN], "fixed original anchors permit retry")
    h.unchanged(initial, "installation recovery never writes")
  else
    enter()
    assert(h.panes[MAIN], "local settings opens the original Mini1 main window")
    eq(refresh().miniDailyScore, 0, "initial score shown by original read")
    eq(view(MAIN).Top.TodayIntegral.NumberTxt.text, "0/2000", "original daily display")
    eq(ledger(), nil, "read does not initialize a persisted history ledger")
    h.unchanged(initial, "original read leaves primary, backup, and energy untouched")
  end
  if case == "natural" then
    for module, fn in pairs({[GAME_WINDOW] = h.getUpvalue(require(GAME_WINDOW).HandleMessage, "message"),
        Activity1_MiniGameController = Activity1_MiniGameController.DeleteFlower,
        Activity1_MiniGameService = Activity1_MiniGameService.MiniGameInfoReq}) do
      eq(debug.getinfo(fn, "S").source, "@" .. module .. ".lua.bytes", "frozen original executable " .. module)
    end
    naturalRound()
    h.unchanged(initial, "opening natural result screen does not write")
    local msg, seq = submit()
    checkPlay(msg)
    local info = finishedScope()
    eq(info.miniDailyStat, status.FINISHED, "day award available after one harvest")
    eq(view(MAIN).Top.TodayIntegral.NumberTxt.text, "75/2000", "original daily display after refresh")
    call(view(MAIN).Botton.RecordBtn)
    eq(view(RECORDS).TipsList.numItems, 1, "original record view displays one row")
    local row = h.node()
    view(RECORDS).TipsList.itemRenderer(0, row)
    eq(row.Tips.ItemList.numItems, 3, "original record view iterates numeric count keys")
    call(view(RECORDS).ReturnBtn)
    local earned = h.snapshot()
    eq(request("ActivityPlayMiniGameReq", msg, seq), 0, "exact original request replay gets original receipt")
    eq(request("ActivityPlayMiniGameReq", msg), 0, "same authorized round new sequence reuses receipt")
    local forged = h.copy(msg)
    eq(request("ActivityPlayMiniGameReq", forged), -1000, "copied same-shape request lacks source")
    msg.records.counts[1], msg.records.point = 3, 85
    eq(request("ActivityPlayMiniGameReq", msg), -1000, "changed original table cannot reuse a permit")
    h.unchanged(earned, "round replays and forgeries never write")
    claimDaily()
    eq(count(21001001), 100, "original daily award inventory")
    claimTask()
    eq(count(21001001), 400, "original first-task award inventory")
    eq(count(21010102), 10, "original first-task grindstones")
    eq(#h.prizes, 2, "original daily and shared task listeners show both rewards")
    eq(refresh().miniDailyStat, status.REWARD, "original day award state after claim")
    eq(refresh().taskList[1].state, status.REWARD, "original first task state after claim")
    local _, _, task, taskSeq, daily, dailySeq = h.captured()
    local claimed = h.snapshot()
    eq(request("ActivityStageTaskRewardReq", task, taskSeq), 0, "same task sequence gets receipt")
    eq(request("ActivityStageTaskRewardReq", task), -1000, "new sequence cannot repeat first task claim")
    eq(request("ActivityRewardMiniGameReq", daily, dailySeq), 0, "same daily sequence gets receipt")
    eq(request("ActivityRewardMiniGameReq", daily), -1000, "new sequence cannot repeat daily claim")
    h.unchanged(claimed, "claim replays never write")
  elseif case == "exit" then
    start()
    harvest(6.1, true)
    call(view(GAME_WINDOW).CloseBtn)
    local elapse = Activity1_MiniGameController.GetElapseTime()
    h.tick()
    eq(Activity1_MiniGameController.GetElapseTime(), elapse, "original cancel dialog pauses play")
    h.clickDialog(false)
    h.tick()
    assert(Activity1_MiniGameController.GetElapseTime() > elapse, "original cancel resumes the clock")
    harvest(17.5)
    local originalInit = h.getUpvalue(require(GAME_WINDOW).InitBtn, "initGame")
    local service = h.getUpvalue(originalInit, "_ENV").Activity1_MiniGameService
    local originalExit, earlyPayload = service.MiniGameSubmitReq
    service.MiniGameSubmitReq = function(counts, point, seconds, ...)
      earlyPayload = {activityId = ACTIVITY, gameId = GAME, playSec = seconds,
        records = {counts = counts, point = point, stamp = 0}}
      return originalExit(counts, point, seconds, ...)
    end
    call(view(GAME_WINDOW).CloseBtn)
    h.clickDialog(true)
    h.flush()
    assert(not h.panes[GAME_WINDOW] and h.panes[MAIN], "confirmed unverified exit returns to main")
    assert(notice("退出结算待核对"), "unfinished rules are visible")
    checkPlay(earlyPayload)
    eq(h.captured(), nil, "original early payload is observed but never sent")
    eq(request("ActivityPlayMiniGameReq", earlyPayload), -1000, "same-shaped early exit request lacks natural authority")
    h.unchanged(initial, "confirmed exit and same-shaped request never write")
  elseif case == "boundaries" then
    start()
    harvest(30.01, true)
    finishTransition()
    submit()
    assert(notice("零分"), "unverified zero score is visible")
    h.unchanged(initial, "zero natural score never writes")
    naturalRound()
    call(view(SUBMIT).AgainBtn)
    h.flush()
    assert(h.panes[MAIN] and not h.panes[COUNTDOWN] and not h.panes[GAME_WINDOW], "retry commits first result and blocks the unverified second round")
    finishedScope()
    local committed = h.snapshot()
    call(view(MAIN).StartBtn)
    assert(not h.panes[GAME_WINDOW], "second round remains pending from the original start button")
    h.setNow(os.time() + 86400)
    call(view(MAIN).StartBtn)
    claimDaily()
    claimTask()
    eq(refresh().miniDailyNum, 1, "unverified cross-day read retains the record")
    assert(notice("跨日"), "unverified day change is visible")
    h.unchanged(committed, "cross-day handling never resets earned state")
  elseif case == "rollback" then
    local write = h.disk.File.WriteAllText
    naturalRound()
    h.disk.File.WriteAllText = function() error("injected persist failure") end
    submit()
    h.disk.File.WriteAllText = write
    h.unchanged(initial, "failed natural-round write rolls back")
    eq(ledger(), nil, "failed natural-round write leaves the history empty")
    naturalRound()
    submit()
    finishedScope()
    local saved = h.snapshot()
    h.disk.File.WriteAllText = function() error("injected award persist failure") end
    claimDaily()
    claimTask()
    h.disk.File.WriteAllText = write
    h.unchanged(saved, "failed award writes roll back inventory and claims")
    eq(#h.prizes, 0, "no original award presentation on failure")
    eq(refresh().miniDailyStat, status.FINISHED, "failed day award remains claimable")
    eq(refresh().taskList[1].state, status.FINISHED, "failed first-task award remains claimable")
  elseif case == "stale-result" then
    start()
    harvest(30.01)
    assert(h.panes[ENDTIPS], "first natural finish opened its animation")
    local old = table.remove(transition, 1)
    UIMgr:CloseToWindow(MAIN)
    call(view(MAIN).ReturnBtn)
    enter()
    start()
    harvest(30.01)
    assert(h.panes[ENDTIPS], "new natural finish opened its own animation")
    old()
    assert(h.panes[ENDTIPS] and not h.panes[SUBMIT], "previous animation cannot open or close current result UI")
    finishTransition()
    assert(h.panes[SUBMIT], "only current original animation opens the current submit window")
    h.unchanged(initial, "undelivered result and stale animation do not write")
    submit()
    finishedScope()
  elseif case == "deferred-countdown" then
    local close = UIMgr.CloseWindow
    local scheduled, gameReady
    h.lifecycle.defer_ready = function(name, ready)
      if name ~= GAME_WINDOW then return end
      gameReady = ready
      return true
    end
    UIMgr.CloseWindow = function(self, name)
      if name ~= COUNTDOWN then return close(self, name) end
      scheduled = function() close(self, name) end
    end
    call(view(MAIN).StartBtn)
    finishTransition()
    assert(scheduled and h.panes[COUNTDOWN], "native close lifecycle may run after the transition callback")
    UIMgr.CloseWindow = close
    scheduled()
    eq(Activity1_MiniGameController.GetElapseTime(), nil, "the armed countdown waits for the game's own view")
    gameReady()
    eq(Activity1_MiniGameController.GetElapseTime(), 0, "matching original countdown close starts the clock")
    harvest(30.01)
    finishTransition()
    submit()
    finishedScope()
  elseif case == "delayed-submit" then
    local oldInit, oldBridge, resultInit, resultBridge, resultReady
    h.lifecycle.defer_init = function(name, init, originalBridge)
      if name ~= SUBMIT then return end
      resultInit, resultBridge = init, originalBridge
      return true
    end
    naturalRound()
    oldInit, oldBridge = resultInit, resultBridge
    UIMgr:CloseToWindow(MAIN)
    call(view(MAIN).ReturnBtn)
    enter()
    naturalRound()
    h.lifecycle.defer_ready = function(name, ready)
      if name ~= SUBMIT then return end
      resultReady = ready
      return true
    end
    resultInit()
    assert(resultReady, "original delayed result initialization requests the view")
    resultReady()
    local button = view(SUBMIT).CloseBtn.onClick.click
    assert(button, "deferred original result initialization did not wire its buttons")
    assert(oldBridge.argTable[1] ~= resultBridge.argTable[1], "separate rounds must carry distinct original submit lists")
    local viewRequests = 0
    require(SUBMIT).OnInit({argTable = {h.copy(resultBridge.argTable[1])}, SetViewAsync = function()
      viewRequests = viewRequests + 1
    end})
    eq(viewRequests, 0, "same contents in a forged result argument cannot request a view")
    resultReady = nil
    resultInit()
    oldInit()
    eq(resultReady, nil, "old and reused result arguments cannot bind the already authorized window again")
    eq(view(SUBMIT).CloseBtn.onClick.click, button, "the owning original button remains bound")
    h.unchanged(initial, "asynchronous result wiring never writes before submit")
    checkPlay(submit())
    finishedScope()
    call(view(MAIN).ReturnBtn)
    resultInit()
    eq(resultReady, nil, "a consumed result argument never becomes an ordinary result after exit")
  elseif case == "stale-countdown-ready" then
    local lateReady, lateInit
    h.lifecycle.defer_ready = function(name, ready)
      if name ~= COUNTDOWN then return end
      lateReady = ready
      return true
    end
    call(view(MAIN).StartBtn)
    assert(lateReady and h.panes[COUNTDOWN], "old countdown opened before the resource was ready")
    UIMgr:CloseToWindow(MAIN)
    call(view(MAIN).ReturnBtn)
    local saved = h.snapshot()
    h.lifecycle.defer_ready = nil
    h.lifecycle.defer_init = function(name, init)
      if name ~= COUNTDOWN then return end
      lateInit = init
      return true
    end
    enter()
    call(view(MAIN).StartBtn)
    assert(lateInit and h.panes[COUNTDOWN], "initialization of a separate countdown is delayed")
    UIMgr:CloseToWindow(MAIN)
    call(view(MAIN).ReturnBtn)
    h.lifecycle.defer_init = nil
    call(menu("丰盈仓廪").AdaptBtn)
    local otherMain = "Activity2MiniGameMainWindow"
    lateReady()
    lateInit()
    assert(h.panes[otherMain] and #transition == 0, "closed Mini1 view callbacks do not touch Mini2")
    h.flush()
    call(view(otherMain).ReturnBtn)
    enter()
    call(view(MAIN).StartBtn)
    assert(h.panes[COUNTDOWN] and #transition == 1, "new countdown has its own original animation")
    lateReady()
    lateInit()
    local staleAnimation = table.remove(transition, 2)
    if staleAnimation then staleAnimation() end
    assert(h.panes[COUNTDOWN], "stale countdown ready callback closed the current countdown")
    eq(Activity1_MiniGameController.GetElapseTime(), nil, "only the owning countdown can start this game")
    finishTransition()
    eq(Activity1_MiniGameController.GetElapseTime(), 0, "the original current countdown starts normally")
    h.unchanged(saved, "both countdown view callbacks leave the ledger untouched")
    harvest(30.01)
    finishTransition()
    submit()
    finishedScope()
  elseif case == "isolation" then
    naturalRound()
    local msg = submit()
    local uid = finishedScope().taskList[1].uid
    local saved = h.snapshot()
    local ordinary = {baseInfo = {activityId = ACTIVITY}, taskList = {{taskId = FIRST_TASK, state = status.NORMAL}}}
    ActivityDungeonData.SaveShowId(1)
    ActivityDungeonData.SetActivityInfo(ordinary, 1)
    ActivityDungeonData.SaveActivityData({id = ACTIVITY}, 1)
    Activity1_MiniGameData.SetMiniGameInfo({gameId = -1})
    Activity1_MiniGameService.MiniGameInfoReq(function() error("ordinary Mini1 callback must be refused") end)
    ActivityDungeonService.ActivityStageTaskRewardReq(ACTIVITY, uid, function() error("ordinary task callback ran") end)
    h.flush()
    eq(Activity1_MiniGameData.GetMiniGameInfo().gameId, -1, "ordinary mini cache remains separate")
    eq(ActivityDungeonData.GetActivityInfo(), ordinary, "ordinary active selection is retained")
    h.unchanged(saved, "ordinary same-ID paths leave the historical store untouched")
    local env = h.getUpvalue(require(MAIN).UpdateInfo, "_ENV")
    env.Activity1_MiniGameService.MiniGameInfoReq(function() error("closed scope callback ran") end)
    local oldDaily = view(MAIN).Botton.TodayTask.onClick.click
    call(view(MAIN).ReturnBtn)
    call(menu("丰盈仓廪").AdaptBtn)
    oldDaily()
    h.flush()
    local otherMain = "Activity2MiniGameMainWindow"
    assert(h.panes[otherMain], "Mini2 remains available after leaving Mini1")
    eq(request("ActivityPlayMiniGameReq", msg), -1000, "old Mini1 round is unusable from Mini2")
    local otherEnv = h.getUpvalue(require(otherMain).UpdateInfo, "_ENV")
    local other = otherEnv.Activity2_MiniGameData.GetMiniGameInfo()
    eq(other.gameId, 70441002, "Mini2 refresh only consumes its own response")
    eq(other.miniDailyNum, 0, "Mini1 round does not become a Mini2 round")
    eq(request("ActivityStageTaskRewardReq", {activityId = ACTIVITY, taskUid = other.taskList[1].uid}), -1000,
      "Mini2 task UID is rejected for the Mini1 activity")
    call(view(otherMain).ReturnBtn)
    enter()
    eq(finishedScope().taskList[1].uid, uid, "fresh window keeps local task identity")
    h.unchanged(saved, "scope switches and delayed replies never write")
    eq(#h.waiter.waitMsgTable, 0, "late queue paths release the original waiter")
    local ordinaryTasks, reentrant = 0, false
    Net.AddListener("ActivityStageTaskRewardRsp", function() ordinaryTasks = ordinaryTasks + 1 end)
    local show = GetItemTips.Show
    GetItemTips.Show = function(rewards)
      show(rewards)
      Activity1_MiniGameService.MiniGameInfoReq(function() reentrant = true end)
    end
    claimTask()
    GetItemTips.Show = show
    eq(count(21010102), 10, "Mini1 task claim still works after both history modules install")
    eq(ordinaryTasks, 0, "shared task response goes only to its original task listener")
    assert(not reentrant, "ordinary service reentry during historical reward presentation has no authority")
  elseif case == "cold-profile" then
    naturalRound()
    local msg = submit()
    local uid = finishedScope().taskList[1].uid
    claimDaily()
    call(view(MAIN).ReturnBtn)
    local defaultSaved = h.snapshot()
    local profiles = require("OfflineProfile")
    local alternate = profiles.new_store("research-mini1")
    alternate.save(h.seeded)
    local alternatePath = h.profilePath:gsub("/default/", "/research-mini1/")
    local productionOpen = io.open
    io.open = function(path, mode)
      if path == "/mem/StarfallOffline/profile-slot.txt" then
        return {read = function() return "research-mini1" end, close = noop}
      end
      return productionOpen(path, mode)
    end
    local function reboot()
      for _, name in ipairs(windows) do package.loaded[name] = nil end
      for _, name in ipairs({"Activity1_MiniGameScriptList", "Activity1_MiniGameService",
          "Activity1_MiniGameData", "Activity1_MiniGameController", "OfflineBootstrap"}) do package.loaded[name] = nil end
      h.waiter.Destroy()
      h.bootNet()
      local offline = require("OfflineBootstrap")
      h.store = offline.store
      offline.installHistoricalMenu(h.account)
      h.account.UpdateAccount()
      enter()
    end
    reboot()
    eq(refresh().miniDailyNum, 0, "alternate profile has zero harvests")
    assert(refresh().taskList[1].uid ~= uid, "alternate profile has its own task identity")
    local alternateSaved = h.disk.File.ReadAllText(alternatePath)
    local alternateBackup = h.disk.File.ReadAllText(alternatePath .. ".bak")
    eq(request("ActivityPlayMiniGameReq", msg), -1000, "prior process request has no permit in another slot")
    eq(h.disk.File.ReadAllText(alternatePath), alternateSaved, "alternate primary never changes on old request")
    eq(h.disk.File.ReadAllText(alternatePath .. ".bak"), alternateBackup, "alternate backup never changes on old request")
    h.unchanged(defaultSaved, "running a different slot preserves primary and backup of the first slot")
    call(view(MAIN).ReturnBtn)
    io.open = productionOpen
    reboot()
    local restored = finishedScope()
    eq(restored.taskList[1].uid, uid, "first task identity survives cold startup")
    eq(restored.records[1].counts[3], 1, "cold startup restores original record count keys")
    eq(restored.miniDailyStat, status.REWARD, "cold startup restores daily claim state")
    eq(restored.taskList[1].state, status.FINISHED, "cold startup restores unclaimed task entitlement")
    eq(count(21001001), 100, "cold startup retains saved daily-award inventory")
  end
  eq(h.crossListeners(), 0, "unowned listeners never consume a history response")
  print("HISTORICAL_MINI1_OK " .. case)
end
