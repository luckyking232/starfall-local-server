local output, folder = print, assert(arg[1])
local function original(name)
  return assert(loadfile(folder .. '/' .. name .. '.lua', 'b'))()
end

original('Util')
original('BaseActivityGameDifficulty')
original('BaseActivityStageGame')
original('BaseActivityStageConfig')
original('BaseTask')
package.preload.ActivityDungeon1002_MiniGameStartWindowByName = function() end
package.preload.ActivityDungeon1002_MiniStart_EndRewardWindowByName = function() end
local game = original('Activity3MiniGameWindow')
local submit = original('Activity3MiniGameSubmitWindow')
local start, time, completed = 1000000, 1000001.75, 0
local activityId, gameId = 70060503, 70441003
ActivityDungeonData = {GetActivityInfo = function()
  return {baseInfo = {activityId = activityId, startStamp = start}, curDay = 100}
end}
Activity3_MiniGameData = {GetMiniGameInfo = function() return {miniDailyNum = completed, curDay = 200} end}
LoginData = {GetCurServerTime = function() return time end}
TableData = {GetTable = function(name) return assert(_G[name]) end}
UIUtil = {SetHolderCenter = function() end, SetEffectToUI = function() end}
SoundUtil = {PlayUISfx = function() end}
SOUND_EVENT_ENUM = {}
WinResConfig = setmetatable({}, {__index = function(_, name) return {name = name} end})
FairyGUI = {EaseType = {}}
function ChangeController(control, page) control.selectedIndex = page end
local transitions = {}
function PlayUITrans(_, _, callback)
  if callback then transitions[#transitions + 1] = callback end
end
local function finishTransitions()
  local pending = transitions
  transitions = {}
  for _, callback in ipairs(pending) do callback() end
end

local requests, listeners, events = {}, {}, {}
local function event(name) events[#events + 1] = name end
local names = {
  'ActivityGetMiniGameReq', 'ActivityGetMiniGameRsp', 'ActivityPlayMiniGameReq',
  'ActivityPlayMiniGameRsp', 'ActivityRewardMiniGameReq', 'ActivityRewardMiniGameRsp',
}
Proto = {MsgName = {}}
for _, name in ipairs(names) do Proto.MsgName[name] = name end
Net = {
  Send = function(name, body, callback)
    requests[#requests + 1] = {name, body, callback}
    event(name)
  end,
  AddListener = function(name, fn) listeners[name] = fn end,
}
WindowMsgEnum = {Activity3_MiniGame = {RESET = 2, REFRESH_MINIGAME_INFO = 3}}
RedDotMgr, RED_DOT_DATA_TYPE = {UpdateNode = function() end}, {}
GetItemTips = {Show = function() event('reward') end}
local info
Activity3_MiniGameData.SetMiniGameInfo = function(msg)
  info = msg
  completed = msg.miniDailyNum
end
local showSubmit = false
function OpenWindow(name) assert(name == 'Activity3MiniGameSubmitWindow'); showSubmit = true end
local dialog
MessageBox = {Show = function(_, confirm, cancel) dialog = {confirm, cancel} end}
T = function(id) return tostring(id) end
UIMgr = {
  SendWindowMessage = function(_, name, id)
    if id == 2 then assert(name == 'Activity3MiniGameWindow'); event('reset'); game.HandleMessage(id)
    else assert(id == 3 and name == 'Activity3MiniGameMainWindow'); event('refresh') end
  end,
  CloseWindow = function(_, name)
    event('close ' .. name)
    if name == 'Activity3MiniGameWindow' then game.OnClose() end
  end,
  CloseToWindow = function(_, name) event('close to ' .. name); game.OnClose() end,
}
original('Activity3_MiniGameService')

local function buttons()
  return {onClick = {
    Set = function(self, callback) self.callback = callback end,
    Clear = function(self) self.callback = nil end,
  }}
end

local function components()
  local middle = {root = {}}
  for id = 1, 31 do
    local arbiter = {rotation = 0}
    function arbiter:TweenRotate(endAngle, duration)
      assert(duration == 0.15)
      return {
        SetEase = function(self) return self end,
        OnComplete = function(_, callback)
          transitions[#transitions + 1] = function() self.rotation = endAngle; callback() end
        end,
      }
    end
    local line = {root = arbiter}
    for direction = 1, 6 do
      line['Line' .. direction .. 'Ctr'] = {}
      line['Line' .. direction] = {root = {GetChild = function() return {} end}, c1Ctr = {}}
    end
    middle['Lattice' .. id] = {root = {}, Lattice = {root = buttons(), Line = line, c1Ctr = {}, c3Ctr = {}}}
  end
  local component = {Main = {MidRegion = middle, BackGround = {BackGroundLoader = {}}, CloseBtn = buttons()}}
  component.Center = function() end
  return component
end
function GetActivityDungeon1002_MiniGameStartWindowUis(component) return component end
function GetActivityDungeon1002_MiniStart_EndRewardWindowUis(component) return component end

local function upvalue(fn, name)
  for index = 1, 100 do
    local key, value = debug.getupvalue(fn, index)
    if key == name then return value end
    if not key then error('missing original upvalue ' .. name) end
  end
end

local function init(component)
  local bridge = {SetViewAsync = function(_, _, _, callback) callback(component) end}
  game.OnInit(bridge)
end

for day = 1, 5 do
  local rows = game.GetCurDifficulty(day)
  assert(#rows == 9 and rows[1].game_grid == day + 3 and rows[9].game_grid == day + 11)
  for index, row in ipairs(rows) do assert(row.id == 70076000 + (day - 1) * 9 + index) end
end
assert(game.GetCurDifficulty(0)[1].id == 70076037)
assert(game.GetCurDifficulty(-1)[1].id == 70076037)
assert(game.GetCurDifficulty(6)[1].id == 70076037)
for _, case in ipairs({{0, 0, 37}, {1, 0, 1}, {86400, 1, 2}, {86401, 2, 12}, {10, 8, 9}, {10, 30, 9}, {432001, 10, 45}}) do
  time, completed = start + case[1], case[2]
  game.InitMap()
  assert(upvalue(game.InitMap, 'curDifficultyData').id == 70076000 + case[3])
end
local stage, config = BaseActivityStageConfig[70440003], BaseActivityStageGame[gameId]
for _, row in ipairs({stage, config}) do
  assert(row.game_day_num == 2 and row.game_day_score == 999999 and row.game_score == 999999)
  assert(row.game_day_reward[1] == '1:21001003:100' and #row.game_task_id == 12)
  for index, id in ipairs(row.game_task_id) do
    local task = assert(BaseTask[id])
    assert(id == 70460300 + index and task.task_condition == 267 and task.task_max == 1)
    assert(task.task_parameter[1] == index and task.task_parameter[2] == activityId and task.task_parameter[3] == gameId)
    assert(task.open_condition[1] == '70020100:1' and task.reward[1] == '1:21010102:10' and task.reward[2] == '1:21001003:300')
  end
end
output('DIFFICULTY 45 rows, 5 x 9; day and ordinal boundary cases 7; task and rewards rows 12 x 2')

local generation, disconnected, failures, emptyRandom, preSolved = 0, 0, 0, 0, 0
local errorFirst
for day = 1, 5 do
  for ordinal = 0, 8 do
    for seed = 1, 16 do
      time, completed = start + (day - 1) * 86400 + 1, ordinal
      transitions = {}
      math.randomseed(seed)
      local ok, failure = pcall(init, components())
      if ok then
        local map = upvalue(game.CreateMap, 'map')
        local special = upvalue(game.CreateMap, 'specialPoints')
        local difficulty = upvalue(game.InitMap, 'curDifficultyData')
        local gridMax = upvalue(game.CreateMap, 'needMaxGrid')
        local occupied = 0
        for x, column in ipairs(map) do
          assert(#column == (x % 2 == 0 and 5 or 4))
          for _, cell in ipairs(column) do
            if cell.type ~= 3 then occupied = occupied + 1 end
          end
        end
        assert(occupied == difficulty.game_grid + 1 and table.getLen(special) == difficulty.game_end + 1)
        if occupied > gridMax then disconnected = disconnected + 1 end
        local _, connected = game.UpdateLine(true)
        if connected >= gridMax and game.CheckSpecialBol(upvalue(game.UpdateLine, 'testLine')) then preSolved = preSolved + 1 end
        generation = generation + 1
      else
        failures = failures + 1
        if tostring(failure):find('interval is empty', 1, true) then emptyRandom = emptyRandom + 1 end
        if not errorFirst then errorFirst = string.format('%d/%d/%d %s', day, ordinal, seed, tostring(failure)) end
      end
      game.OnClose()
    end
  end
end
output(string.format('GENERATE 720 samples, ok=%d error=%d empty_random=%d occupied_gt_baseline=%d pre_solved_after_shuffle=%d',
  generation, failures, emptyRandom, disconnected, preSolved))
if errorFirst then output('FIRST_GENERATION_ERROR ' .. errorFirst) end

time, completed = start + 1.75, 0
transitions = {}
math.randomseed(1)
local view = components()
init(view)
finishTransitions()
local function click(control) assert(control.onClick.callback)() end
click(view.Main.CloseBtn)
assert(dialog[1].touchCallback and not dialog[2].touchCallback and #requests == 0)
local initial = upvalue(game.CreateMap, 'needMaxGrid')
local function solveWithOriginalClicks()
  showSubmit = false
  local map = upvalue(game.CreateMap, 'map')
  for _, column in ipairs(map) do
    for _, cell in ipairs(column) do
      if not showSubmit and cell.type ~= 3 then
        local rotation = cell.lattice.Line.root
        while not showSubmit and rotation.rotation ~= 0 do
          local old = rotation.rotation
          click(cell.lattice.root)
          assert(rotation.rotation == old and not cell.lattice.root.touchable)
          finishTransitions()
          assert(rotation.rotation == (old + 60) % 360)
          finishTransitions()
        end
      end
    end
  end
  assert(showSubmit)
  local connected = upvalue(game.UpdateLine, 'testLine')
  local special = upvalue(game.CreateMap, 'specialPoints')
  assert(game.CheckSpecialBol(connected))
  local impaired = SimpleCopy(connected)
  local point
  for key, degree in pairs(special) do
    if degree > 0 and table.getLen(impaired[key]) == degree then point = key; break end
  end
  assert(point)
  impaired[point][next(impaired[point])] = nil
  assert(not game.CheckSpecialBol(impaired))
  return map
end
local map = solveWithOriginalClicks()
assert(#requests == 0)
local result = {Center = function() end, Main = {CloseBtn = buttons(), AgainBtn = buttons(), TitleTxt = {}, WordTxt = {}}}
UIUtil.SetText = function() end
submit.OnInit({SetViewAsync = function(_, _, _, callback) callback(result) end})
local function receive(name, body, request)
  listeners[name](body)
  if request and request[3] then request[3](body) end
end
local function assertPlay(request)
  local name, body = request[1], request[2]
  assert(name == 'ActivityPlayMiniGameReq' and body.activityId == activityId and body.gameId == gameId)
  assert(body.playSec == 1 and body.extStat == nil and next(body.records.counts) == nil)
  assert(body.records.point == 1 and body.records.stamp == math.floor(time))
end
click(result.Main.AgainBtn)
assertPlay(requests[1])
receive('ActivityPlayMiniGameRsp', {}, requests[1])
assert(events[2] == 'ActivityGetMiniGameReq' and events[3] == 'close Activity3MiniGameSubmitWindow')
receive('ActivityGetMiniGameRsp', {gameId = gameId, miniDailyNum = 1}, requests[2])
assert(events[4] == 'refresh' and events[5] == 'reset' and info.miniDailyNum == 1)
assert(upvalue(game.CreateMap, 'map') ~= map and upvalue(game.InitMap, 'curDifficultyData').id == 70076002)
finishTransitions()
solveWithOriginalClicks()
assert(#requests == 2)
submit.OnClose()
submit.OnInit({SetViewAsync = function(_, _, _, callback) callback(result) end})
click(result.Main.CloseBtn)
assertPlay(requests[3])
receive('ActivityPlayMiniGameRsp', {}, requests[3])
assert(events[7] == 'ActivityGetMiniGameReq' and events[8] == 'close to Activity3MiniGameMainWindow')
transitions = {}
init(components())
local view2 = upvalue(game.InitBtn, 'uis')
local before = #requests
click(view2.Main.CloseBtn)
dialog[1].touchCallback()
assert(#requests == before and not upvalue(game.InitBtn, 'uis'))
Activity3_MiniGameService.MiniGameGetDailyRewardReq()
local daily = requests[#requests]
assert(daily[1] == 'ActivityRewardMiniGameReq' and daily[2].gameId == gameId and daily[2].activityId == activityId and daily[2].subId == nil)
receive('ActivityRewardMiniGameRsp', {rewards = {}}, daily)
assert(events[#events - 1] == 'reward' and events[#events] == 'ActivityGetMiniGameReq')
output(string.format('ORIGINAL_CALLBACKS pass; first solved baseline=%d; submit/again/info/reset/close/abandon/daily order verified', initial))
