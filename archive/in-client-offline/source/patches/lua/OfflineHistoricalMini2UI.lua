local domain = require("OfflineHistoricalMini2")
local bridge = require("OfflineHistoricalMiniGameUI")
local physics = require("OfflineHistoricalMini2Physics")
local M = {}
local upvalue, overrideEnvironment = bridge.upvalue, bridge.override_environment

local function installRound(game, hooks, service, gameUIEnv, mini)
  local warn = bridge.warn
  local startIndex, start = upvalue(game.UpdateInfo, "StartGame")
  upvalue(start, "controller")
  local originalController = require("Activity2_MiniGameController")
  local drop = originalController.DropReadyFruit
  assert(type(originalController.Start) == "function" and type(drop) == "function"
    and type(World) == "table" and type(World.step) == "function", "丰盈仓廪缺少原客户端物理接口")
  local worldIndex = upvalue(drop, "world")
  local function protectWorld(...)
    local _, world = debug.getupvalue(drop, worldIndex)
    physics.install(world)
    return ...
  end
  local combineIndex, combine = upvalue(start, "OnCombine")
  local finishIndex, finish = upvalue(start, "OnGameOver")
  hooks.stage_upvalue(start, combineIndex, function(point, transform, level)
    local round = hooks.round()
    if round and not round.finished then
      local weight = type(level) == "number" and math.tointeger(level) and level >= 2
        and tonumber(hooks.scope().stage.game_config[level])
      if not weight or weight <= 0 or round.point > 0x7fffffff - weight then
        round.invalid = true
        return
      end
      round.point = round.point + weight
    end
    return combine(point, transform, level)
  end)
  hooks.stage_upvalue(start, finishIndex, function(elapse)
    local round = hooks.round()
    if round and not round.finished then
      round.finished, round.seconds = true, math.floor(elapse)
    end
    return finish(elapse)
  end)
  hooks.stage_upvalue(game.UpdateInfo, startIndex, function(...)
    if not hooks.scope() then return start(...) end
    local reason = mini.begin_block(hooks.scope().stage)
    if reason then
      local owner = hooks.scope()
      warn(reason)
      LeanTween.delayedCall(0.001, function()
        if hooks.scope() == owner then UIMgr:CloseToWindow(hooks.main_name()) end
      end)
      return
    end
    hooks.begin({point = 0})
    return protectWorld(start(...))
  end)
  local initGame, closeGame = game.InitBtn, game.OnClose
  upvalue(initGame, "_ENV")
  hooks.stage_field(game, "InitBtn", function()
    local owner = hooks.scope()
    overrideEnvironment(initGame, {Activity2_MiniGameService = setmetatable({
      MiniGameSubmitReq = function(...)
        if not owner then return service.MiniGameSubmitReq(...) end
        if hooks.scope() ~= owner then return end
        warn("退出结算待核对，未计入收获")
        UIMgr:CloseToWindow(hooks.main_name())
      end,
    }, {__index = service})}, gameUIEnv)
    return initGame()
  end)
  hooks.stage_field(game, "OnClose", function(...)
    hooks.clear_round()
    return closeGame(...)
  end)
end

function M.new(mini, net, session, runtime)
  return bridge.new({
    title = "丰盈仓廪", activityId = domain.activityId, config = domain.config,
    windows = "Activity2MiniGame", script = "Activity2_MiniGame", redDot = "MiniGame2",
    install_round = installRound,
  }, mini, net, session, runtime)
end

return M
