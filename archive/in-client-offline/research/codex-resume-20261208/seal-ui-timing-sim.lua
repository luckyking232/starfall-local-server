-- Execute original SealWindow/SealService/SealData with deterministic UI and wire doubles.
local game = assert(arg[1], "provide the path to game-source-134405")
local function noop() end

local function upvalue(fn, name, ...)
  for i = 1, math.huge do
    local key, value = debug.getupvalue(fn, i)
    assert(key, "missing upvalue " .. name)
    if key == name then
      if select("#", ...) > 0 then debug.setupvalue(fn, i, ...) end
      return value
    end
  end
end

local function node()
  return setmetatable({}, {__index = function(self, key)
    local child = key == "GetChild" and function(obj, name) return obj[name] end
        or key == "GetChildAt" and function(obj, i) return obj[i] end
        or key == "Set" and function(obj, callback) obj.call = callback end
        or node()
    self[key] = child
    return child
  end})
end

local function rig(startLevel)
  local env = setmetatable({}, {__index = _G})
  local ui, gesture = node(), node()
  local region, listeners, request = ui.Main.SealRegion, {}, nil
  local bar = region.LevelRegion.ExpProgressBar
  local clock, events, trace, state = 0, {}, {}, {value = 0}
  setmetatable(bar, {
    __index = function(self, key)
      if key == "value" then return state.value end
      local child = key == "GetChild" and function(obj, name) return obj[name] end or node()
      self[key] = child
      return child
    end,
    __newindex = function(self, key, value)
      if key ~= "value" then rawset(self, key, value); return end
      trace[#trace + 1] = string.format("%.3f setter %.2f to %.2f", clock, state.value, value)
      if state.value ~= value then
        if state.tween then
          state.tween.cancelled = true
          state.tween = nil
          trace[#trace + 1] = string.format("%.3f setter killed tween without OnComplete", clock)
        end
        state.value = value
      end
    end,
  })
  local function after(delay, apply)
    events[#events + 1] = {at = clock + delay, apply = apply}
  end
  local function untilTime(when)
    while #events > 0 do
      table.sort(events, function(a, b) return a.at < b.at end)
      if events[1].at > when then break end
      local event = table.remove(events, 1)
      clock = event.at
      event.apply()
    end
    clock = when
  end
  local transition = {}
  function transition:Play(callback)
    trace[#trace + 1] = string.format("%.3f starts transition", clock)
    if self.finish then self.finish() end -- FairyGUI _Play invokes prior completion.
    local finish
    finish = function()
      if self.finish ~= finish then return end
      self.finish = nil
      callback()
    end
    self.finish = finish
    after(0.130, finish) -- Chosen interleaving, not the APK's measured duration.
  end
  function bar:GetTransition(name) assert(name == "up"); return transition end
  function bar:TweenValue(value, duration)
    trace[#trace + 1] = string.format("%.3f starts tween %.2f (%.3f)", clock, value, duration)
    assert(state.tween == nil, "only the current progress tween should be active")
    local tween = {}
    state.value, state.tween = value, tween
    function tween:OnComplete(callback)
      after(duration + 0.003, function()
        if self.cancelled then return end
        assert(state.tween == self)
        state.tween = nil
        callback()
      end)
      return self
    end
    return tween
  end

  env.require, env.Color, env.ChangeUIController = noop, noop, noop
  env.T = function(value) return tostring(value) end
  env.ProtoEnum = {ATTR_ID = {ATK = 1, DEF = 2, MAX_HP = 3}}
  env.Proto = {MsgName = setmetatable({}, {__index = function(_, key) return key end})}
  env.TableData = {
    GetTable = function(name)
      assert(name == "BaseSealJob")
      return {{id = 1, job = 1, seal_big_id = 1}}
    end,
    GetConfig = function(id, name)
      local key = id - 1000
      if name == "BaseSealBigLevelUp" then return {add_attr = {"0:1:" .. key}, cost = {"0:123:1"}} end
      if name == "BaseSealBigQualityUp" then
        return {level_max = 15 + key * 15, add_attr = {}, cost = {}, show_type = 0}
      end
      if name == "BaseSealBigAddUp" then return {add_attr = 0, cost = {}, level_condition = 1} end
      if name == "BaseAttribute" then return {display_name = function() return "ATK" end} end
      error(name)
    end,
  }
  env.table = setmetatable({keyof = function(values, target, field)
    for key, item in pairs(values) do
      if (field and item[field] or item) == target then return key end
    end
  end}, {__index = table})
  env.Split = function(value)
    local parts = {}
    for part in value:gmatch("[^:]+") do parts[#parts + 1] = part end
    return parts
  end
  env.ActorData = {GetItemCount = function() return 9999 end}
  env.COMMON_ITEM_ID = {GAME_COIN = 99}
  env.EnterClampUtil, env.FEATURE_ENUM = {WhetherToEnter = function() return true end}, {}
  env.LongPressGesture = {GetLongPressGesture = function() return gesture end}
  env.Mathf = {FloorToInt = math.floor}
  env.WinResConfig, env.RedDotMgr = {SealWindow = {name = "SealWindow"}}, {UpdateNodeByWindowName = noop}
  env.SoundUtil = {PlayUISfx = noop}
  env.UIUtil = {SetText = function(obj, value, key) (key and obj[key] or obj).text = tostring(value) end,
    InitAssetsTips = noop, SetEffectToUI = noop}
  env.Net = {AddListener = function(name, listener) listeners[name] = listener end,
    Send = function(name, payload, success, failure)
      assert(name == "SealBigLevelupReq" and request == nil)
      request = {payload = payload, success = success, failure = failure}
    end}
  local function loadOriginal(name)
    return assert(loadfile(game .. "/" .. name .. ".lua", "t", env))()
  end
  local function row(level)
    return {job = 1, bigSealLevel = level, bigSealQuality = 0, bigSealAddUpLevel = 0, sealIds = {}}
  end
  env.SealData = loadOriginal("SealData")
  env.SealService = loadOriginal("SealService")
  local window = loadOriginal("SealWindow")
  local refresh = upvalue(upvalue(window.UpdateInfo, "SelectTab"), "RefreshMainSealPanel")
  local renderAttributes = upvalue(refresh, "RefreshAttributeAdditions")
  local play = upvalue(refresh, "PlayMainSealLevelUpAnimation")
  upvalue(refresh, "uis", ui)
  upvalue(refresh, "selectedTabIndex", 1)
  env.SealData.UpdateSealInfo(row(startLevel))
  refresh(1, 1)
  renderAttributes(1)

  local function action(when)
    untilTime(when)
    gesture.onAction.call()
  end
  local function reply(delay)
    local pending = assert(request)
    after(delay or 0.001, function()
      request = nil
      local response = {info = row(pending.payload.toLevel)}
      listeners.SealBigLevelupRsp(response)
      pending.success(response)
    end)
  end
  local function reject()
    local pending = assert(request)
    after(0.001, function()
      request = nil
      if pending.failure then pending.failure(-1000) end
    end)
  end
  local function read()
    local attr = node()
    ui.Main.AttributeList.itemRenderer(0, attr)
    return env.SealData.GetEquippedSealsInfoByJob(1).bigSealLevel,
      tonumber(bar.LevelTxt.text), tonumber(attr.NumberTxt.text),
      upvalue(play, "levelUpTweener"), state.tween
  end
  return {action = action, reply = reply, reject = reject, untilTime = untilTime, read = read, trace = trace,
    waiting = function() return upvalue(refresh, "waitMsg") end}
end

local control = rig(3)
control.action(0)
control.reply()
control.untilTime(1)
local cache, ui, attr, handle, live = control.read()
assert(cache == 4 and ui == 4 and attr == 4 and handle == nil and live == nil)
print("CONTROL cache=4 level=4 leftAttribute=4")

local race = rig(3)
for _, tick in ipairs({0, 0.125, 0.250}) do
  race.action(tick)
  race.reply()
end
race.untilTime(0.3)
cache, ui, attr, handle, live = race.read()
assert(cache == 6 and ui == 6 and attr == 6 and handle and handle.cancelled and live == nil,
  string.format("cache=%s ui=%s attr=%s handle=%s cancelled=%s live=%s trace=%s",
    cache, ui, attr, tostring(handle), tostring(handle and handle.cancelled), tostring(live), table.concat(race.trace, ",")))
for step = 1, 9 do
  race.action(0.250 + step * 0.125)
  race.reply()
end
race.untilTime(10)
cache, ui, attr, handle, live = race.read()
assert(cache == 15 and ui == 6 and attr == 6 and handle and handle.cancelled and live == nil)
for _, line in ipairs(race.trace) do print(line) end
print("RACE cache=15 level=6 leftAttribute=6 LuaHandle=cancelled nativeActive=false")

local rejected = rig(0)
rejected.action(0)
rejected.reject()
rejected.untilTime(0.150)
cache, ui, attr = rejected.read()
assert(cache == 0 and ui == 2 and attr == 1 and rejected.waiting())
rejected.untilTime(1)
cache, ui, attr = rejected.read()
assert(cache == 0 and ui == 1 and attr == 1 and rejected.waiting())
print("REJECTION cache=0 afterPreview=2 afterTransition=1 leftAttribute=1 wait=true")
