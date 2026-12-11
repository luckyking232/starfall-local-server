local M = {}
local PLAY = "ActivityPlayMiniGameReq"
local MINI_RESPONSES = {"ActivityGetMiniGameRsp", "ActivityPlayMiniGameRsp", "ActivityRewardMiniGameRsp"}
local menus = setmetatable({}, {__mode = "k"})

local function upvalue(fn, name)
  for index = 1, math.huge do
    local key, value = debug.getupvalue(fn, index)
    assert(key, "历史小游戏缺少原客户端接口 " .. name)
    if key == name then return index, value end
  end
end

local function prepareEnvironment(fn, replacements, originalEnvironment)
  local index, globals = upvalue(fn, "_ENV")
  local environment = setmetatable(replacements, {__index = originalEnvironment or globals})
  if originalEnvironment then
    -- The original InitBtn's newly wired callbacks inherit this cell; earlier views keep their own.
    local function capture() return environment end
    local previous
    local function oldCell() return previous end
    debug.upvaluejoin(oldCell, 1, fn, index)
    return environment, function() debug.upvaluejoin(fn, index, capture, 1) end,
      function() debug.upvaluejoin(fn, index, oldCell, 1) end
  end
  return environment, function() debug.setupvalue(fn, index, environment) end,
    function() debug.setupvalue(fn, index, globals) end
end

local function overrideEnvironment(fn, replacements, originalEnvironment)
  local _, apply = prepareEnvironment(fn, replacements, originalEnvironment)
  apply()
end

local function bindUpvalue(fn, index, value)
  local function capture() return value end
  debug.upvaluejoin(fn, index, capture, 1)
end

local function warn(reason)
  FloatTipsUtil.ShowWarnTips(reason)
end

M.upvalue, M.bind_upvalue, M.override_environment, M.warn = upvalue, bindUpvalue, overrideEnvironment, warn

function M.installation(label)
  local changes, hooks = {}, {}
  local function stage(apply, undo)
    changes[#changes + 1] = {apply = apply, undo = undo}
  end
  function hooks.stage_environment(fn, replacements, originalEnvironment)
    local environment, apply, undo = prepareEnvironment(fn, replacements, originalEnvironment)
    stage(apply, undo)
    return environment
  end
  function hooks.stage_field(module, field, replacement)
    local original = module[field]
    assert(type(original) == "function", label .. "缺少原客户端接口 " .. field)
    stage(function() module[field] = replacement end, function() module[field] = original end)
  end
  function hooks.stage_upvalue(fn, index, replacement)
    local _, original = debug.getupvalue(fn, index)
    stage(function() debug.setupvalue(fn, index, replacement) end,
      function() debug.setupvalue(fn, index, original) end)
  end
  function hooks.apply()
    for index, change in ipairs(changes) do
      local applied, reason = pcall(change.apply)
      if not applied then
        local undoErrors = {}
        for undo = index, 1, -1 do
          local restored, failure = pcall(changes[undo].undo)
          if not restored then
            undoErrors[#undoErrors + 1] = string.format("步骤 %d：%s", undo, tostring(failure))
          end
        end
        if #undoErrors > 0 then
          error(tostring(reason) .. "\n历史入口撤销异常：" .. table.concat(undoErrors, "\n"), 0)
        end
        error(reason, 0)
      end
    end
  end
  return hooks
end

function M.dispatch_owned(runtime, net, responseId, envelope, listener, delivery)
  local handler = runtime.netHandler
  local row = handler.handles[responseId]
  if not row then return false end
  local owned = {}
  for _, entry in ipairs(row.table) do
    if entry.func == listener and not entry.markRemove then owned[#owned + 1] = entry end
  end
  if #owned == 0 then return false end
  local run, delivered = handler.RunHandles, false
  handler.RunHandles = function(self, listeners, data)
    local previous = runtime.delivery
    local selected = not delivered and listeners == row.table
    if selected then
      delivered = true
      runtime.delivery = delivery
    else
      runtime.delivery = nil
    end
    local called, reason = pcall(run, self, selected and owned or listeners, data)
    runtime.delivery = previous
    if not called then error(reason, 0) end
  end
  local ok, failure = pcall(net.LuaMsgDispatcher, responseId, envelope)
  handler.RunHandles = run
  if not ok then error(failure, 0) end
  return true
end

function M.new(settings, mini, net, session, runtime)
  runtime = runtime or {}
  local MAIN, GAME, SUBMIT = settings.windows .. "MainWindow", settings.windows .. "Window", settings.windows .. "SubmitWindow"
  local SERVICE, DATA = settings.script .. "Service", settings.script .. "Data"
  local ui = {}
  local mode, activeRound, submitting, requestOwner, taskView
  local nonce = 0
  local bridgeInstalled
  local originalListeners = {}
  local requests = setmetatable({}, {__mode = "k"})

  local function callRequest(owner, fn, ...)
    if not owner then return fn(...) end
    if owner ~= mode then return end
    local previous = requestOwner
    requestOwner = owner
    local ok, result = pcall(fn, ...)
    requestOwner = previous
    if not ok then error(result, 0) end
    return result
  end

  local function originalSend(name, msg, ...)
    local owner = requestOwner
    if not owner or owner ~= mode then return net.Send(name, msg, ...) end
    local round
    if name == PLAY and submitting and msg.records.counts == submitting.counts then round = submitting.round end
    requests[msg] = {scope = owner, name = name, activityId = msg.activityId,
      gameId = msg.gameId, uid = msg.taskUid, round = round}
    -- Scope applies only to this original sender. Reentrant calls during delivery must opt in independently.
    requestOwner = nil
    local ok, result = pcall(net.Send, name, msg, ...)
    requestOwner = owner
    if not ok then error(result, 0) end
    return result
  end

  local function leave()
    if runtime.scope == mode then runtime.scope = nil end
    mode, activeRound, submitting, taskView = nil, nil, nil, nil
  end

  local function install()
    if bridgeInstalled then return end
    local installation = M.installation("历史小游戏")
    local stageEnvironment, stageField, stageUpvalue = installation.stage_environment,
      installation.stage_field, installation.stage_upvalue
    ld("ActivityDungeon")
    local _, handler = upvalue(net.AddListener, "handler")
    runtime.netHandler = handler
    local addListener = net.AddListener

    net.AddListener = function(name, fn, owner)
      for _, expected in ipairs(MINI_RESPONSES) do
        if expected == name then originalListeners[name] = fn break end
      end
      return addListener(name, fn, owner)
    end
    local ok, failure = pcall(ld, settings.script)
    net.AddListener = addListener
    if not ok then error(failure, 0) end
    local service = _G[SERVICE]
    local serviceSource = debug.getinfo(service.MiniGameInfoReq, "S").source
    for _, name in ipairs(MINI_RESPONSES) do
      local row = runtime.netHandler.handles[Proto.MsgIdByName[name]]
      if not originalListeners[name] and serviceSource and serviceSource:find(SERVICE, 1, true) then
        -- Activity 2 may have been visited before the history entry.
        for _, entry in ipairs(row and row.table or {}) do
          if debug.getinfo(entry.func, "S").source == serviceSource then originalListeners[name] = entry.func end
        end
      end
      assert(originalListeners[name], settings.title .. "原响应监听器缺失 " .. name)
    end
    local stageTaskRequest = ActivityDungeonService.ActivityStageTaskRewardReq
    local serviceNet = setmetatable({Send = originalSend}, {__index = net})
    if not runtime.taskInstalled then
      local stageTaskReply = ActivityDungeonService.ActivityStageTaskRewardRsp
      local _, taskReplyEnv = upvalue(stageTaskReply, "_ENV")
      stageEnvironment(stageTaskReply, {ActivityDungeonData = {
        UpdateOneTask = function(task)
          local delivery = runtime.delivery
          if delivery and delivery.sharedTask then
            delivery.scope.info.taskList[task.taskId] = task
          else
            ActivityDungeonData.UpdateOneTask(task)
          end
        end,
      }}, taskReplyEnv)
      local _, taskRequestEnv = upvalue(stageTaskRequest, "_ENV")
      stageEnvironment(stageTaskRequest, {Net = setmetatable({
        Send = function(...) return (runtime.taskSend or net.Send)(...) end,
      }, {__index = net})}, taskRequestEnv)
    end

    -- Give only the participating original Lua modules a view of the historical context.
    -- The original current show ID and other activity entries remain in the original data module.
    local activityData = setmetatable({
      GetActivityInfo = function()
        if mode then return mode.info end
        return ActivityDungeonData.GetActivityInfo()
      end,
      GetActivityData = function()
        if mode then return mode.stage end
        return ActivityDungeonData.GetActivityData()
      end,
    }, {__index = ActivityDungeonData})
    local originalMiniData = _G[DATA]
    local miniData = {
      GetMiniGameInfo = function()
        if mode then return mode.miniInfo end
        return originalMiniData.GetMiniGameInfo()
      end,
    }
    local serviceData = {
      GetActivityInfo = function()
        if requestOwner then return requestOwner.info end
        return ActivityDungeonData.GetActivityInfo()
      end,
    }
    local serviceCache = {
      SetMiniGameInfo = function(info)
        local delivery = runtime.delivery
        if delivery and delivery.scope == mode then
          mode.miniInfo = info
        else
          originalMiniData.SetMiniGameInfo(info)
        end
      end,
    }
    stageEnvironment(service.MiniGameInfoReq, {
      ActivityDungeonData = serviceData, [DATA] = serviceCache, Net = serviceNet,
      UIMgr = setmetatable({
        SendWindowMessage = function(_, name, ...)
          local delivery = runtime.delivery
          if not mode or delivery and delivery.scope == mode or name ~= WinResConfig[MAIN].name then
            return UIMgr:SendWindowMessage(name, ...)
          end
        end,
      }, {__index = UIMgr}),
    })
    local function historyInfoAfterReply(...)
      local delivery = runtime.delivery
      local owner = delivery and delivery.scope
      return callRequest(owner, service.MiniGameInfoReq, ...)
    end
    for _, name in ipairs({"ActivityPlayMiniGameRsp", "ActivityRewardMiniGameRsp"}) do
      local listener = originalListeners[name]
      local index, original = upvalue(listener, "MiniGameInfoReq")
      assert(original == service.MiniGameInfoReq, settings.title .. "原刷新接口不一致")
      stageUpvalue(listener, index, historyInfoAfterReply)
    end
    local function boundService(owner)
      return {
        MiniGameInfoReq = function(...) return callRequest(owner, service.MiniGameInfoReq, ...) end,
        MiniGameGetDailyRewardReq = function(...) return callRequest(owner, service.MiniGameGetDailyRewardReq, ...) end,
      }
    end
    local function participants()
      return {ActivityDungeonData = activityData, [DATA] = miniData,
        [SERVICE] = {MiniGameInfoReq = function(...) return callRequest(mode, service.MiniGameInfoReq, ...) end}}
    end

    local main = require(MAIN)
    local mainEnvironment = participants()
    local dailyRedDot, taskRedDot = settings.redDot .. "_DailyTaskRewardable", settings.redDot .. "_TaskRewardable"
    mainEnvironment.RedDotActivityDungeon = {
      [dailyRedDot] = function()
        if not mode then return RedDotActivityDungeon[dailyRedDot]() end
        local info = miniData.GetMiniGameInfo()
        return info and info.miniDailyStat == ProtoEnum.TASK_STATE.FINISHED
      end,
      [taskRedDot] = function()
        if not mode then return RedDotActivityDungeon[taskRedDot]() end
        local info = miniData.GetMiniGameInfo()
        for _, task in ipairs(info and info.taskList or {}) do
          if task.state == ProtoEnum.TASK_STATE.FINISHED then return true end
        end
      end,
    }
    local mainUIEnv = stageEnvironment(main.UpdateInfo, mainEnvironment)
    local initMain, closeMain = main.InitBtn, main.OnClose
    upvalue(initMain, "_ENV")
    local _, refreshMain = upvalue(main.HandleMessage, "RefreshPanelInfo")
    upvalue(refreshMain, "_ENV")
    local openMain = main.OnInit
    local openRoundWindow
    stageField(main, "OnInit", function(...)
      overrideEnvironment(refreshMain, {[SERVICE] = boundService(mode)}, mainUIEnv)
      return openMain(...)
    end)
    stageField(main, "InitBtn", function()
      local owner = mode
      overrideEnvironment(initMain, {OpenWindow = function(name, ...)
        if owner and mode ~= owner then return end
        local openingGame = name == WinResConfig[GAME].name
        if owner and (openingGame or settings.countdown and name == WinResConfig[settings.countdown].name) then
          local reason = mini.begin_block(owner.stage)
          if reason then
            if openingGame then warn(reason) end
            return
          end
          if openRoundWindow then return openRoundWindow(name, ...) end
        end
        return OpenWindow(name, ...)
      end}, mainUIEnv)
      return initMain()
    end)
    stageField(main, "OnClose", function(...)
      leave()
      return closeMain(...)
    end)
    local task = require(settings.windows .. "TaskWindow")
    local taskUIEnv = stageEnvironment(task.UpdateInfo, participants())
    local _, refreshTasks = upvalue(task.UpdateInfo, "RefreshRewardList")
    upvalue(refreshTasks, "_ENV")
    local openTasks, closeTasks = task.OnInit, task.OnClose
    stageField(task, "OnInit", function(...)
      local owner, view = mode, {}
      taskView = view
      local function request(fn, ...)
        if taskView == view then return callRequest(owner, fn, ...) end
      end
      overrideEnvironment(refreshTasks, {[SERVICE] = {
          MiniGameInfoReq = function(...) return request(service.MiniGameInfoReq, ...) end,
        },
        ActivityDungeonService = {
          ActivityStageTaskRewardReq = function(...)
            local previous = runtime.taskSend
            runtime.taskSend = originalSend
            local ok, result = pcall(request, stageTaskRequest, ...)
            runtime.taskSend = previous
            if not ok then error(result, 0) end
            return result
          end,
        }}, taskUIEnv)
      return openTasks(...)
    end)
    stageField(task, "OnClose", function(...)
      taskView = nil
      return closeTasks(...)
    end)
    stageEnvironment(require(settings.windows .. "RecordWindow").UpdateInfo, participants())

    local game = require(GAME)
    local gameUIEnv = stageEnvironment(game.UpdateInfo, participants())
    local hooks = {
      stage_environment = stageEnvironment, stage_field = stageField, stage_upvalue = stageUpvalue,
      scope = function() return mode end,
      round = function() return activeRound end,
      clear_round = function() activeRound = nil end,
      main_name = function() return WinResConfig[MAIN].name end,
      begin = function(round)
        nonce = nonce + 1
        round.id, round.owner = tostring(session) .. ":" .. tostring(nonce), mode
        round.dayMarker = mini.start_marker()
        activeRound = round
        return round
      end,
    }
    local roundSubmitOwner
    roundSubmitOwner, openRoundWindow = settings.install_round(game, hooks, service, gameUIEnv, mini)
    local submit = require(SUBMIT)
    local initSubmit = submit.InitBtn
    local _, submitButtonsEnv = upvalue(initSubmit, "_ENV")
    stageField(submit, "InitBtn", function()
      local owner = mode
      local round = roundSubmitOwner and roundSubmitOwner() or (not roundSubmitOwner and activeRound)
      local function stillOwnsResult()
        return not owner or mode == owner and round and activeRound == round
      end
      overrideEnvironment(initSubmit, {
        ActivityDungeonData = activityData,
        OpenWindow = function(name, ...)
          if not stillOwnsResult() then return end
          if owner and settings.countdown and name == WinResConfig[settings.countdown].name then
            local reason = mini.begin_block(owner.stage)
            if reason then warn(reason) UIMgr:CloseToWindow(WinResConfig[MAIN].name) return end
            if openRoundWindow then return openRoundWindow(name, ...) end
          end
          return OpenWindow(name, ...)
        end,
        UIMgr = settings.countdown and setmetatable({
          SendWindowMessage = function(_, ...) if stillOwnsResult() then return UIMgr:SendWindowMessage(...) end end,
          CloseWindow = function(_, ...) if stillOwnsResult() then return UIMgr:CloseWindow(...) end end,
          CloseToWindow = function(_, ...) if stillOwnsResult() then return UIMgr:CloseToWindow(...) end end,
        }, {__index = UIMgr}),
        [SERVICE] = setmetatable({
        MiniGameSubmitReq = function(counts, point, seconds, callback)
          if not owner then return service.MiniGameSubmitReq(counts, point, seconds, callback) end
          if mode ~= owner or round and activeRound ~= round then return end
          if roundSubmitOwner and round and roundSubmitOwner() ~= round then return end
          local reason
          if not round or not round.finished or round.invalid or point ~= round.point or seconds ~= round.seconds then
            reason = "原局结算无效，未计入收获"
          elseif round.point == 0 then
            reason = "零分规则待核对，未计入收获"
          elseif settings.submit_valid and not settings.submit_valid(counts, round, owner.stage) then
            reason = "原局结算无效，未计入收获"
          elseif not round.committed then
            reason = mini.begin_block(owner.stage)
            if not reason and round.dayMarker ~= mini.start_marker() then reason = "跨日规则待核对，已保留成绩" end
          end
          if reason then
            warn(reason)
            UIMgr:CloseToWindow(WinResConfig[MAIN].name)
            return
          end
          submitting = {round = round, counts = counts}
          local submitted, failure = pcall(callRequest, owner, service.MiniGameSubmitReq, counts, point, seconds, callback and function(reply)
            if mode == owner and activeRound == round and not round.callbackUsed then
              round.callbackUsed = true
              callback(reply)
            end
          end)
          submitting = nil
          if not submitted then error(failure, 0) end
        end,
      }, {__index = service})}, submitButtonsEnv)
      return initSubmit()
    end)
    -- Every original module and closure anchor has been checked before the first change.
    installation.apply()
    runtime.taskInstalled, bridgeInstalled = true, true
  end

  local function open()
    if runtime.scope or UIMgr:IsWindowOpen(WinResConfig[MAIN].name) then return end
    local ok, failure = pcall(function()
      local stage = settings.config()
      install()
      mode = {stage = stage, info = {baseInfo = {activityId = settings.activityId}, taskList = {}}}
      runtime.scope = mode
      if OpenWindow(WinResConfig[MAIN].name) == false then leave() return end
      warn("本地历史模式 · " .. settings.title)
    end)
    if not ok then
      leave()
      print("[Offline] " .. settings.title .. "历史入口加载失败：" .. tostring(failure))
      warn("本地历史入口暂不可用")
    end
  end

  ui.open, ui.title = open, settings.title

  function ui.install_settings(window)
    M.install_settings(window, {ui})
  end

  function ui.capture(name, msg)
    local issued = requests[msg]
    if not issued or issued.scope ~= mode or issued.name ~= name or issued.activityId ~= msg.activityId
        or issued.gameId ~= msg.gameId or issued.uid ~= msg.taskUid then
      return
    end
    local context = {scope = mode, ui = ui, domain = mini}
    if name == PLAY then
      local round = issued.round
      if round and round.owner == mode and (round == activeRound or round.committed) then context.round = round end
    end
    return context
  end

  function ui.committed(context)
    if context and context.round then context.round.committed = true end
  end

  function ui.current(context)
    return not context or mode == context.scope
  end

  function ui.dispatch(context, responseId, responseName, envelope)
    if not context then return net.LuaMsgDispatcher(responseId, envelope) end
    local sharedTask = responseName == "ActivityStageTaskRewardRsp"
    local listener = sharedTask and ActivityDungeonService.ActivityStageTaskRewardRsp or originalListeners[responseName]
    return M.dispatch_owned(runtime, net, responseId, envelope, listener, {scope = context.scope, sharedTask = sharedTask})
  end

  return ui
end

function M.install_settings(window, entries)
  if menus[window] then menus[window] = entries return end
  local update = window.UpdateAccount
  local index = upvalue(update, "uis")
  menus[window] = entries
  window.UpdateAccount = function(...)
    update(...)
    local _, views = debug.getupvalue(update, index)
    local list = views.Main.GameSet.SetUI.SetTipsList
    for _, entry in ipairs(menus[window]) do
      window.UpdateSetTips(list:AddItemFromPool(), {iconIndex = 15, c1Index = 4,
        name = "本地历史模式", tips = entry.title, btnTxt = "进入", clickFunc = entry.open})
    end
  end
end

return M
