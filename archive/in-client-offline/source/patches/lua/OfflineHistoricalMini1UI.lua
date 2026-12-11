local domain = require("OfflineHistoricalMini1")
local bridge = require("OfflineHistoricalMiniGameUI")
local M = {}
local GAME = "ActivityMiniGameWindow"
local COUNTDOWN, ENDTIPS, SUBMIT = "ActivityMiniGameCountdownWindow", "ActivityMiniGameEndTipsWindow", "ActivityMiniGameSubmitWindow"
local upvalue, warn = bridge.upvalue, bridge.warn

local function installRound(game, hooks, service, gameUIEnv, mini)
  local controller = Activity1_MiniGameController
  local updateGame, initGame, closeGame, message = game.UpdateInfo, game.InitBtn, game.OnClose, game.HandleMessage
  local openGame = game.OnInit
  local _, originalController = upvalue(message, "controller")
  local clickControllerIndex, clickController = upvalue(updateGame, "controller")
  local endIndex, originalEnd = upvalue(message, "OnEnd")
  local countdown, endTips, submit = require(COUNTDOWN), require(ENDTIPS), require(SUBMIT)
  local updateCountdown, initSubmit = countdown.UpdateInfo, submit.OnInit
  local initCountdown, closeCountdown, closeSubmit = countdown.OnInit, countdown.OnClose, submit.OnClose
  local updateEndTips, initEndTips = endTips.UpdateInfo, endTips.OnInit
  local endCallbackIndex = upvalue(updateEndTips, "callback")
  upvalue(updateCountdown, "_ENV")
  local _, openSubmit = upvalue(originalEnd, "OpenSubmitWindow")
  local submitListIndex = upvalue(openSubmit, "submitlist")
  upvalue(initGame, "_ENV")
  assert(controller == originalController and controller == clickController
    and type(controller.Start) == "function" and type(controller.DeleteFlower) == "function"
    and type(controller.Exit) == "function" and type(controller.GetElapseTime) == "function",
    "花田采撷缺少原控制器接口")

  local view, countdownView, starting, ending, submitRound
  local endCallbacks = setmetatable({}, {__mode = "k"})
  local submitRequests = setmetatable({}, {__mode = "k"})
  local function current(candidate)
    return candidate and view == candidate and hooks.scope() == candidate.owner and not candidate.closing
  end
  local function currentRound(round)
    return round and hooks.round() == round and current(round.view)
  end
  local function currentCountdown(timer)
    return timer and countdownView == timer and current(timer.gameView)
  end
  local function argument(originalBridge)
    return originalBridge.argTable and originalBridge.argTable[1]
  end
  local function ownerless()
    return not hooks.scope()
  end
  local function ownedView(init, originalBridge, method, isCurrent)
    local delivered = false
    return init(setmetatable({[method] = function(_, package, name, ready)
      return originalBridge[method](originalBridge, package, name, function(...)
        if delivered or not isCurrent() then return end
        delivered = true
        return ready(...)
      end)
    end}, {__index = originalBridge}))
  end

  local function openRoundWindow(name, layer)
    if UIMgr:IsWindowOpen(name) then return false end
    if name == WinResConfig[GAME].name then
      if current(view) then return false end
      view = {owner = hooks.scope()}
      return OpenWindow(name, layer, view)
    end
    if not current(view) or currentCountdown(countdownView) then return end
    countdownView = {gameView = view}
    return OpenWindow(name, layer, countdownView)
  end
  hooks.stage_field(game, "OnInit", function(originalBridge)
    local gameView = argument(originalBridge)
    if not hooks.scope() and not gameView then return ownedView(openGame, originalBridge, "SetView", ownerless) end
    if not current(gameView) or gameView.initialized then return end
    gameView.initialized = true
    return ownedView(openGame, originalBridge, "SetView", function() return current(gameView) end)
  end)
  hooks.stage_field(game, "UpdateInfo", function(...)
    local owner = hooks.scope()
    local gameView = view
    local clickController = controller
    if owner then
      clickController = setmetatable({DeleteFlower = function(index)
        local round = hooks.round()
        if not currentRound(round) or round.view ~= gameView or round.finished then return false end
        local success, kind = controller.DeleteFlower(index)
        if success then
          local points = owner.stage.game_config[kind]
          if not points then
            round.invalid = true
          else
            round.counts[kind] = (round.counts[kind] or 0) + 1
            round.point = round.point + points
          end
        end
        return success, kind
      end}, {__index = controller})
    end
    -- Only click handlers made by the original UpdateInfo inherit this controller cell.
    bridge.bind_upvalue(updateGame, clickControllerIndex, clickController)
    return updateGame(...)
  end)

  hooks.stage_field(countdown, "OnInit", function(originalBridge)
    local timer = argument(originalBridge)
    if not hooks.scope() and not timer then return ownedView(initCountdown, originalBridge, "SetViewAsync", ownerless) end
    if not currentCountdown(timer) or timer.initialized then return end
    timer.initialized = true
    return ownedView(initCountdown, originalBridge, "SetViewAsync", function() return currentCountdown(timer) end)
  end)
  hooks.stage_environment(updateCountdown, {PlayUITrans = function(obj, name, done, delay, times, first, last, ignoreScale, reverse, tick)
    local timer = countdownView
    local function active()
      if timer then return currentCountdown(timer) end
      return ownerless()
    end
    local function finish()
      if not active() or timer and timer.finished then return end
      if timer then timer.finished = true end
      return done()
    end
    local function update(...)
      if active() and tick then return tick(...) end
    end
    return PlayUITrans(obj, name, finish, delay, times, first, last, ignoreScale, reverse, update)
  end})
  hooks.stage_field(countdown, "OnClose", function(...)
    local timer = countdownView
    if currentCountdown(timer) and timer.finished then starting = timer.gameView end
    countdownView = nil
    return closeCountdown(...)
  end)
  hooks.stage_field(game, "HandleMessage", function(id, ...)
    if hooks.scope() and id == WindowMsgEnum.Activity1_MiniGame.START_GAME then
      local gameView = starting
      if not current(gameView) or not gameView.ready then return end
      starting = nil
      local previous = hooks.round()
      if previous and not previous.finished then return end
      local reason = mini.begin_block(gameView.owner.stage)
      if reason then
        warn(reason)
        UIMgr:CloseToWindow(hooks.main_name())
        return
      end
      -- Each round gives the original click handlers and result window their own list.
      local submitList = {}
      debug.setupvalue(openSubmit, submitListIndex, submitList)
      hooks.begin({view = gameView, submitList = submitList, counts = {}, point = 0, seconds = 180})
    end
    return message(id, ...)
  end)

  local _, endEnvironment = upvalue(originalEnd, "_ENV")
  hooks.stage_environment(originalEnd, {OpenWindow = function(name, layer, callback, ...)
    local round = ending
    if not round or name ~= WinResConfig[ENDTIPS].name then return OpenWindow(name, layer, callback, ...) end
    local function openResult()
      if not currentRound(round) or not round.tipsClosed or callback ~= openSubmit or round.resultOpened then return end
      local _, submitList = debug.getupvalue(openSubmit, submitListIndex)
      if submitList ~= round.submitList then return end
      round.resultOpened = true
      submitRequests[submitList] = round
      local ok, reason = pcall(callback)
      if not ok then round.resultClosed = true error(reason, 0) end
    end
    endCallbacks[openResult] = round
    return OpenWindow(name, layer, openResult, ...)
  end}, endEnvironment)
  hooks.stage_environment(updateEndTips, {PlayUITrans = function(obj, name, done, ...)
    local _, callback = debug.getupvalue(updateEndTips, endCallbackIndex)
    local round = endCallbacks[callback]
    return PlayUITrans(obj, name, function()
      if not round then
        if not hooks.scope() then return done() end
        return
      end
      if not currentRound(round) or round.tipsClosed then return end
      round.tipsClosed = true
      return done()
    end, ...)
  end})
  hooks.stage_field(endTips, "OnInit", function(originalBridge)
    local round = endCallbacks[argument(originalBridge)]
    if not round and not hooks.scope() then return ownedView(initEndTips, originalBridge, "SetViewAsync", ownerless) end
    if not currentRound(round) then return end
    return ownedView(initEndTips, originalBridge, "SetViewAsync", function() return currentRound(round) end)
  end)
  hooks.stage_upvalue(message, endIndex, function(...)
    if not hooks.scope() then return originalEnd(...) end
    local round = hooks.round()
    if not round or not current(round.view) or round.finished or controller.GetElapseTime() <= 30 then return end
    round.finished = true
    ending = round
    local ok, reason = pcall(originalEnd, ...)
    ending = nil
    if not ok then error(reason, 0) end
  end)

  hooks.stage_field(submit, "OnInit", function(originalBridge)
    local submitList = argument(originalBridge)
    local round = submitRequests[submitList]
    if not round and not hooks.scope() then return ownedView(initSubmit, originalBridge, "SetViewAsync", ownerless) end
    if not currentRound(round) or round.resultInitialized or round.resultClosed then return end
    round.resultInitialized = true
    submitRound = round
    return ownedView(initSubmit, originalBridge, "SetViewAsync", function()
      return submitRound == round and currentRound(round)
    end)
  end)
  hooks.stage_field(submit, "OnClose", function(...)
    local round = hooks.round()
    if round then round.resultClosed = true end
    submitRound = nil
    return closeSubmit(...)
  end)

  hooks.stage_field(game, "InitBtn", function()
    local owner, gameView = hooks.scope(), view
    bridge.override_environment(initGame, {Activity1_MiniGameService = setmetatable({
      MiniGameSubmitReq = function(counts, point, seconds, exit)
        if not owner then return service.MiniGameSubmitReq(counts, point, seconds, exit) end
        if not current(gameView) then return end
        gameView.closing = true
        warn("退出结算待核对，未计入收获")
        return exit()
      end,
    }, {__index = service})}, gameUIEnv)
    local result = initGame()
    if current(gameView) then
      gameView.ready = true
      if starting == gameView then game.HandleMessage(WindowMsgEnum.Activity1_MiniGame.START_GAME) end
    end
    return result
  end)
  hooks.stage_field(game, "OnClose", function(...)
    if current(view) then controller.Exit() end
    view, countdownView, starting, submitRound = nil, nil, nil, nil
    hooks.clear_round()
    return closeGame(...)
  end)
  return function() return submitRound end, openRoundWindow
end

function M.new(mini, net, session, runtime)
  return bridge.new({
    title = "花田采撷", activityId = domain.activityId, config = domain.config,
    windows = "ActivityMiniGame", script = "Activity1_MiniGame", redDot = "MiniGame1",
    countdown = COUNTDOWN, install_round = installRound,
    submit_valid = domain.round_counts,
  }, mini, net, session, runtime)
end

return M
