local root, game, case = arg[1], arg[2], arg[3]
package.path = game .. "/?.lua;" .. root .. "/patches/lua/?.lua;" .. package.path

local function noop() end
local function equal(actual, expected, label)
  assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function upvalue(fn, key)
  for i = 1, math.huge do
    local name, value = debug.getupvalue(fn, i)
    assert(name, "missing original upvalue " .. key)
    if name == key then return value end
  end
end
function table.keyof(values, target, field)
  for key, value in pairs(values) do
    if (field and value[field] or value) == target then return key end
  end
end
function table.clear(values)
  for key in pairs(values) do values[key] = nil end
end
function Split(value)
  local parts = {}
  for part in value:gmatch("[^:]+") do parts[#parts + 1] = part end
  return parts
end

local clock, events, eventId = 0, {}, 0
local function after(delay, callback)
  eventId = eventId + 1
  events[eventId] = {at = clock + delay, callback = callback}
  return eventId
end
local function advance(when)
  while true do
    local id, nextEvent
    for key, event in pairs(events) do
      if not nextEvent or event.at < nextEvent.at or event.at == nextEvent.at and key < id then
        id, nextEvent = key, event
      end
    end
    if not nextEvent or nextEvent.at > when then break end
    clock, events[id] = nextEvent.at, nil
    nextEvent.callback()
  end
  clock = when
end
LeanTween = {
  delayedCall = function(delay, callback) return {id = after(delay, callback)} end,
  cancel = function(id) events[id] = nil end,
}
local function event()
  return {
    Set = function(self, callback) self.callback = callback end,
    Add = function(self, callback) self.extra = callback end,
    Remove = function(self, callback) if self.extra == callback then self.extra = nil end end,
    Call = function(self, ...)
      if self.callback then self.callback(...) end
      if self.extra then self.extra(...) end
    end,
  }
end
local function controller(initial)
  local changed = event()
  return setmetatable({onChanged = changed}, {
    __index = function(_, key) if key == "selectedIndex" then return initial end end,
    __newindex = function(object, key, value)
      if key ~= "selectedIndex" then rawset(object, key, value); return end
      if initial ~= value then initial = value; changed:Call() end
    end,
  })
end
local function node()
  return setmetatable({numChildren = 0, touchable = true}, {__index = function(self, key)
    local child
    if key == "GetChild" then child = function(obj, name) return obj[name] end
    elseif key == "GetChildAt" then child = function(obj, i) return obj[i] end
    elseif key == "onClick" then child = event()
    elseif type(key) == "string" and key:match("Ctr$") then child = controller(0)
    else child = node() end
    self[key] = child
    return child
  end})
end

local trace, sounds, effects, popups, warnings = {}, {}, {}, {}, {}
local function newUI()
  local ui = node()
  ui.Main.c1Ctr = controller(2)
  local levelRegion = ui.Main.SealRegion.LevelRegion
  local bar = levelRegion.ExpProgressBar
  local reads = getmetatable(bar).__index
  local value, activeTween = 0, nil
  local transition = {playing = false}
  local endTransition, transitionId
  function transition:Stop(_, dispatch)
    if transitionId then LeanTween.cancel(transitionId) end
    local finish = endTransition
    endTransition, self.playing = nil, false
    if dispatch and finish then finish() end
  end
  function transition:Play(callback)
    trace[#trace + 1] = {event = "play", at = clock}
    self:Stop(true, true) -- A second FairyGUI Play completes the previous callback synchronously.
    self.playing, endTransition = true, callback
    transitionId = after(0.130, function() self:Stop(true, true) end)
    -- 0.130 and the frame offset below are chosen interleavings, not APK timing.
  end
  setmetatable(bar, {
    __index = function(self, key)
      if key == "value" then return value end
      return reads(self, key)
    end,
    __newindex = function(self, key, newValue)
      if key ~= "value" then rawset(self, key, newValue); return end
      if newValue ~= value then
        if activeTween then
          trace[#trace + 1] = {event = "setter-cancel", at = clock}
          activeTween:Kill(false)
        end
        value = newValue
      end
    end,
  })
  function bar:GetTransition(name) equal(name, "up", "transition"); return transition end
  function bar:TweenValue(target, duration)
    equal(activeTween, nil, "no overlapping progress tweens")
    trace[#trace + 1] = {event = "tween", at = clock, duration = duration, value = target}
    local tween = {}
    value, activeTween = target, tween
    function tween:Kill(complete)
      if activeTween ~= self then return end
      LeanTween.cancel(self.id)
      activeTween, self.killed = nil, true
      if complete then self.complete() end
    end
    function tween:OnComplete(callback)
      self.complete = callback
      self.id = after(duration + 0.003, function() self:Kill(true) end)
      return self
    end
    return tween
  end
  function bar:nativeTween() return activeTween end
  return ui
end

local socket = {InitLua = noop}
GTween = {
  GetTween = function(bar, property) equal(property, 1, "progress property"); return bar:nativeTween() end,
  IsTweening = function(bar) return bar:nativeTween() ~= nil end,
}
CS = {LuaSocketManager = {Singleton = socket}, FairyGUI = {TweenPropType = {Progress = 1}}}
local gestures = setmetatable({}, {__mode = "k"})
LongPressGesture = {GetLongPressGesture = function(button)
  if not gestures[button] then gestures[button] = {onBegin = event(), onAction = event(), onEnd = event()} end
  return gestures[button]
end}
CS.FairyGUI.LongPressGesture = LongPressGesture
FairyGUI = {ButtonMode = {Check = 1}}
Stage = {inst = {CancelClick = noop}}
T, Color, ChangeUIController = tostring, noop, noop
printWarning, printError, PrintTable = noop, noop, noop
EnterClampUtil, FEATURE_ENUM = {WhetherToEnter = function() return true end}, {}
Mathf = {FloorToInt = math.floor}
WinResConfig = {SealWindow = {name = "SealWindow"}, NetCheckWindow = {name = "NetCheckWindow"},
  MainSealLevelUpTipsWindow = {name = "MainSealLevelUpTipsWindow"}}
WindowMsgEnum = {SealWindow = {CHANGE_SELECTED_TAB = 1, PLAY_BREAKTHROUGH_EFFECT = 2}}
RED_DOT_DATA_TYPE = {}
RedDotMgr = {UpdateNodeByWindowName = noop, AddNode = noop, RemoveNode = noop}
PLAYER_PREF_ENUM = {ENTER_MAIN_SEAL_AMPLIFY_PANEL = 1, ENTER_MAIN_SEAL_PANEL = 2}
PlayerPrefsUtil = {GetInt = function() return 1 end, SetInt = noop}
ResourceManager = {Instantiate = noop}
CurrencyReturnWindow = {SetCurrencyReturn = noop}
SealMgr = {IsEquipped = noop}
GuideData = {CanShowCaption = function() return false end}
UIUtil = {
  SetText = function(obj, value, key) (key and obj[key] or obj).text = tostring(value) end,
  InitAssetsTips = noop, SetHolderCenter = noop, SetObjectToUI = noop, SetBtnText = noop,
  SetEffectToUI = function(name) effects[#effects + 1] = name end,
}
SoundUtil = {PlayUISfx = function(name) sounds[#sounds + 1] = name end}
FloatTipsUtil = {ShowWarnTips = function(message) warnings[#warnings + 1] = message end}
OpenWindow = function(name, _, job) popups[#popups + 1] = {name = name, job = job} end
UIMgr = {IsWindowOpen = function() return true end, HideWindow = noop, IsShowFromHide = function(self) return self.reshow end}
ActorMgr, LoginData = {}, {GetCurServerTime = function() return math.floor(clock) end}
COMMON_ITEM_ID = {GAME_COIN = 21000003}

-- UI view data comes from the original tables. Only feature gates and native objects are doubled.
package.loaded.ExploreDevelop_DevelopWindowByName = true
package.loaded.ErrorCode = {DealError = noop}
package.loaded.Protoc = {load = function() return true end}
package.loaded.pb = {option = noop, encode = function(_, body) return body end, decode = function(_, body) return body end}
local loadTable = require("TableData")
TableData = setmetatable({GetConfig = function(id, name, ...)
  if name == "BaseFeature" then return {} end
  if name == "BaseErrorCode" then return {text = function() return tostring(id) end} end
  return loadTable.GetConfig(id, name, ...)
end}, {__index = loadTable})
Json = require("Json")
Net = require("Net")
local waiter = require("MsgWaiter")
SealData = require("SealData")
local files = {}
Application = {persistentDataPath = "/memory"}
CS.System = {IO = {
  Directory = {CreateDirectory = noop},
  File = {
    Exists = function(path) return files[path] ~= nil end,
    ReadAllText = function(path) return assert(files[path]) end,
    WriteAllText = function(path, data) files[path] = data end,
    Copy = function(source, target) files[target] = assert(files[source]) end,
    Delete = function(path) files[path] = nil end,
  },
}}
local store = require("OfflineProfile").new_store("seal-ui")
local uin, startingFunds = 9007199254741011, 1000000
local jobs = SealData.GetSealJobConfigs()
local job1, job2 = jobs[1].job, jobs[2].job
local start = case == "pending" and 0 or case == "breakthrough" and 15 or 3
local materialIds = {21000501, 21000502, 21000003, 21000511, 21000512, 21000521}
local items, wearInfos = {}, {}
for i, id in ipairs(materialIds) do
  items[i] = {itemUid = i, itemId = id, count = startingFunds, uin = uin, expireStamp = 0}
end
for index, job in ipairs(jobs) do
  wearInfos[index] = {job = job.job, sealIds = {}, bigSealLevel = index == 1 and start or 8,
    bigSealQuality = 0, bigSealAddUpLevel = 1, uin = uin}
end
store.save({actor = {uin = uin}, items = items, nextItemUid = 100, wearInfos = wearInfos})
local seals = require("OfflineSeals").new(store, 1)
local function funds(id)
  for _, item in ipairs(store.load().items) do if item.itemId == id then return item.count end end
  return 0
end
ActorData = {
  GetItems = function() return store.load().items end,
  GetItemCount = function(id) return case == "materials" and startingFunds or funds(id) end,
}
local nextDelay
local requests, codes = {}, {}
function socket:Send(id, message)
  local name = Proto.MsgNameByID[id]
  requests[#requests + 1] = {name = name, body = message.body, seq = message.head.sequence}
  local applied, reply = pcall(assert(seals.handlers[name]), message.body, message.head)
  local code = not applied and -1 or reply._offlineDisabledReason and -1000 or 0
  local read = code == 0 and seals.delivery_reader(name, reply)
  local delay = nextDelay or 0.001
  nextDelay = nil
  after(delay, function()
    codes[#codes + 1] = code
    Net.LuaMsgDispatcher(id + 100000, {head = {retCode = code, sequence = message.head.sequence},
      body = read and read() or applied and reply or {}})
  end)
end

SealService = require("SealService")
local window = require("SealWindow")
local originalRefresh = upvalue(upvalue(window.UpdateInfo, "SelectTab"), "RefreshMainSealPanel")
local originalPlay = upvalue(originalRefresh, "PlayMainSealLevelUpAnimation")
local install = package.searchpath("OfflineSealUI", package.path) and require("OfflineSealUI").install
if install and case ~= "installation" then install(window) end

local ui, bar, gesture
local function open()
  ui = newUI()
  local levelRegion = ui.Main.SealRegion.LevelRegion
  bar = levelRegion.ExpProgressBar
  gesture = LongPressGesture.GetLongPressGesture(levelRegion.UpBtn)
  GetExploreDevelop_DevelopWindowUis = function() return ui end
  window.OnInit({SetViewAsync = function(_, _, _, callback) callback({Center = noop}) end})
  advance(clock + 0.002)
  window.OnShown()
  equal(ui.Main.SealRegion.TabList.numItems, 1, "original number of main seal tabs")
end
local context = {inputEvent = {touchId = 1}, StopPropagation = noop}
local function begin() gesture.onBegin:Call(context) end
local function press(when) advance(when); gesture.onAction:Call(context) end
local function release() gesture.onEnd:Call(context) end
local function click() ui.Main.SealRegion.LevelRegion.UpBtn.onClick:Call(context) end
local function switch(tab, list)
  local button = node()
  list.itemRenderer(tab - 1, button)
  button.onClick:Call(context)
end
local function selectJob(tab) switch(tab, ui.Main.TabList) end
local function selectSubpage(tab) switch(tab, ui.Main.SealRegion.TabList) end
local function cached(job) return SealData.GetEquippedSealsInfoByJob(job) end
local function visible()
  local left, right, cost = node(), node(), node()
  local levelRegion = ui.Main.SealRegion.LevelRegion
  if ui.Main.AttributeList.numItems > 0 then ui.Main.AttributeList.itemRenderer(0, left) end
  if levelRegion.AttributeRegion.AttributeList.numItems > 0 then
    levelRegion.AttributeRegion.AttributeList.itemRenderer(0, right)
  end
  UIUtil.SetIconById = noop
  if levelRegion.SpendList.numItems > 0 then levelRegion.SpendList.itemRenderer(0, cost) end
  return tonumber(bar.LevelTxt.text), tonumber(left.NumberTxt.text), tonumber(right.Number2Txt.text),
    tonumber(bar.Level1Txt.text), tonumber(cost.NumberTxt.text)
end
local function handle() return upvalue(originalPlay, "levelUpTweener") end
local function waiting() return upvalue(originalRefresh, "waitMsg") end
local function settled(jobIndex, level)
  local job = jobs[jobIndex].job
  local info = cached(job)
  equal(info.bigSealLevel, level, "original SealData level")
  local expected = math.max(level, 1)
  local row = SealData.GetMainSealLevelUpConfig(jobIndex, expected)
  local quality = SealData.GetMainSealQualityUpConfig(jobIndex, info.bigSealQuality)
  local attr = tonumber(Split(row.add_attr[1])[3])
  for _, addition in ipairs(quality.add_attr) do
    if Split(addition)[2] == Split(row.add_attr[1])[2] then attr = attr + tonumber(Split(addition)[3]) end
  end
  local text, left, right, threshold, cost = visible()
  equal(text, expected, "final visible level")
  equal(left, attr, "final left attribute")
  if expected ~= quality.level_max then
    equal(right, attr, "final right attribute")
    equal(cost, tonumber(Split(row.cost[1])[3]), "current material cost")
  end
  equal(threshold, quality.level_max, "final cap")
  assert(math.abs(bar.value - (expected - 1) / (quality.level_max - 1) * 100) < 1e-8)
  equal(handle(), nil, "original Lua tween reference")
  equal(bar:nativeTween(), nil, "native progress tween")
  equal(bar:GetTransition("up").playing, false, "native level transition")
  equal(waiting() == true, false, "window wait")
  equal(#waiter.waitMsgTable, 0, "original message waiters")
  equal(next(events), nil, "scheduled callbacks after settle")
end
local function updateProfile(update)
  local profile = store.load()
  update(profile)
  store.save(profile)
end

open()
equal(gesture.trigger, 0.5, "original long-press threshold")
equal(gesture.interval, 0.125, "original long-press repeat interval")
local initial = clock
local firstRevision = store.revision()
if case == "single" then
  click()
  advance(initial + 1)
  settled(1, 4)
  equal(#requests, 2, "wear fetch and one click request")
  equal(sounds[#sounds], "event:/sfx/sfx_ui/ui_sys/ui_yuantu_honor_lvup", "original level-up sound")
  equal(trace[1].duration, 0.1, "original single click duration")
elseif case == "race" then
  begin()
  for step = 0, 11 do press(initial + step * 0.125) end
  release()
  advance(initial + 2)
  local renderedLevel, renderedLeft = visible()
  local cancellation
  for _, record in ipairs(trace) do if record.event == "setter-cancel" then cancellation = record.at - initial end end
  print(("RACE cache=%s level=%s left=%s handle=%s native=%s setterCancellation=%s"):format(cached(job1).bigSealLevel,
    renderedLevel, renderedLeft, tostring(handle() ~= nil), tostring(bar:nativeTween() ~= nil), tostring(cancellation)))
  settled(1, 15)
  for _, record in ipairs(trace) do equal(record.event == "setter-cancel", false, "render never cancels live progress") end
  local expectedCost = 0
  for level = 3, 14 do
    expectedCost = expectedCost + tonumber(Split(SealData.GetMainSealLevelUpConfig(1, level).cost[1])[3])
  end
  equal(funds(21000501), startingFunds - expectedCost, "aggregate level costs consumed once")
  equal(trace[1].duration, 0.125, "original held tween duration")
elseif case == "late" then
  begin()
  nextDelay = 0.200
  press(initial)
  press(initial + 0.125)
  release()
  advance(initial + 1)
  settled(1, 4)
  equal(#requests, 2, "release does not send a queued level")
  begin()
  nextDelay = 0.250
  press(clock)
  press(clock + 0.125)
  press(clock + 0.124)
  local before = #requests
  press(clock + 0.126)
  equal(#requests, before + 1, "held levels coalesce after a delayed response")
  release()
  advance(clock + 1)
  settled(1, 8)
  equal(requests[#requests].body.toLevel, 8, "coalesced multi-level target")
elseif case == "selection" or case == "subpage" then
  begin()
  nextDelay = 0.350
  press(initial)
  local index = 1
  if case == "selection" then selectJob(2); index = 2 else selectSubpage(2) end
  local oldSounds, oldEffects = #sounds, #effects
  advance(initial + 1)
  equal(cached(job1).bigSealLevel, 4, "late response updated its own job")
  equal(#sounds, oldSounds, "old response played no sound")
  equal(#effects, oldEffects, "old response played no effect")
  equal(#popups, 0, "old response opened no popup")
  if case == "selection" then
    settled(index, 8)
    equal(ui.Main.TabList.selectedIndex, 1, "selected job retained")
    selectJob(1)
    settled(1, 4)
  else
    equal(ui.Main.SealRegion.TabList.selectedIndex, 1, "selected subpage retained")
    selectSubpage(1)
    settled(1, 4)
  end
elseif case == "wear-view" then
  nextDelay = 0.250
  click()
  local region = ui.Main.EquipmentRegion
  region.Slot1Btn.onClick:Call(context)
  equal(ui.Main.c1Ctr.selectedIndex, 1, "original worn-seal list is active")
  local beforeSounds = #sounds
  advance(initial + 0.400)
  equal(cached(job1).bigSealLevel, 4, "late response preserves original service cache update")
  equal(#sounds, beforeSounds, "wear view has no old growth sound")
  region.root.onClick:Call(context)
  equal(ui.Main.c1Ctr.selectedIndex, 2, "original main seals are active again")
  settled(1, 4)
elseif case == "lifecycle" then
  nextDelay = 0.340
  click()
  if window.OnHide then window.OnHide() end
  UIMgr.reshow = true
  window.OnShown()
  UIMgr.reshow = false
  local oldSounds = #sounds
  advance(initial + 0.345)
  equal(#sounds, oldSounds, "hidden generation has no success sound after showing again")
  settled(1, 4)
  nextDelay = 0.250
  click()
  window.OnClose()
  open()
  advance(initial + 1)
  equal(#sounds, oldSounds, "closed window did not animate on new instance")
  settled(1, 5)
elseif case == "breakthrough" then
  click()
  advance(initial + 0.090)
  equal(ui.root.touchable, false, "original popup delay disables touch")
  advance(initial + 0.5)
  equal(cached(job1).bigSealQuality, 1, "original cache breakthrough quality")
  equal(#popups, 1, "original breakthrough popup")
  equal(popups[1].job, 1, "original breakthrough job index")
  equal(ui.root.touchable, true, "original popup restored touch")
  settled(1, 15)
  local beforeEffects = #effects
  window.HandleMessage(WindowMsgEnum.SealWindow.PLAY_BREAKTHROUGH_EFFECT)
  equal(#effects, beforeEffects + 2, "original popup dismissal effects")

  selectJob(2)
  updateProfile(function(profile) profile.wearInfos[2].bigSealLevel = 15 end)
  SealData.UpdateSealInfo(store.load().wearInfos[2])
  selectJob(1)
  selectJob(2)
  click()
  advance(clock + 0.002)
  equal(ui.root.touchable, false, "second breakthrough delay entered")
  selectJob(1)
  advance(clock + 1)
  equal(#popups, 1, "old breakthrough popup cancelled on selection")
  equal(ui.root.touchable, true, "selection restores touch")
  equal(cached(job2).bigSealQuality, 1, "second breakthrough recorded for its own job")
elseif case == "pending" or case == "materials" then
  if case == "materials" then
    updateProfile(function(profile) profile.items = {} end)
    firstRevision = store.revision()
  end
  begin()
  press(initial)
  press(initial + 0.125)
  press(initial + 0.250)
  release()
  advance(initial + 0.7)
  equal(#requests, 2, "rejected touch submits only one request")
  equal(codes[2], case == "pending" and -1000 or -1, "original error branch retCode")
  equal(#warnings, 1, "original Net warned")
  equal(store.revision(), firstRevision, "failure produced no writes")
  settled(1, start)
  if case == "materials" then updateProfile(function(profile) profile.items = items end) end
  begin()
  press(clock)
  release()
  equal(requests[3].body.toLevel, math.max(1, start) + 1, "next touch derives its target from cache")
  advance(clock + 1)
  settled(1, case == "pending" and 0 or 4)
elseif case == "old-error" or case == "closed-error" then
  updateProfile(function(profile) profile.items = {} end)
  -- The client cache can see old inventory until the next synchronization.
  ActorData.GetItemCount = function() return startingFunds end
  nextDelay = 0.200
  click()
  updateProfile(function(profile) profile.items = items end)
  local index = 1
  if case == "old-error" then selectJob(2); index = 2 else window.OnClose(); open() end
  nextDelay = 0.320
  click()
  advance(initial + 0.250)
  equal(waiting(), true, "old error cannot release the new request")
  equal(#warnings, 1, "old error remains a genuine Net warning")
  advance(initial + 1)
  settled(index, index == 1 and 4 or 9)
elseif case == "cancelled" then
  click()
  advance(initial + 0.002)
  assert(handle() and bar:nativeTween(), "progress tween started")
  bar:nativeTween():Kill(false)
  advance(initial + 1)
  settled(1, 4)
  equal(#requests, 2, "native cancellation did not resend the transaction")
elseif case == "old-success-reordered" then
  nextDelay = 0.450
  click()
  local oldSequence = requests[#requests].seq
  window.OnClose()
  open()
  equal(cached(job1).bigSealLevel, 4, "new window loaded already committed level")
  click()
  local newSequence = requests[#requests].seq
  assert(oldSequence ~= newSequence, "growth requests have distinct sequences")
  equal(#waiter.waitMsgTable, 2, "original MsgWaiter tracks two unconsumed growth sequences")
  advance(initial + 0.350)
  equal(cached(job1).bigSealLevel, 5, "new request already replied")
  equal(#waiter.waitMsgTable, 1, "old growth waiter still exists")
  local before = visible()
  equal(before, 5, "new view already showed its growth")
  local beforeSounds, beforeRevision = #sounds, store.revision()
  advance(initial + 1)
  local profile = store.load()
  print(("REORDER stored=%s cache=%s before=%s after=%s oldSequence=%s newSequence=%s remaining=%s"):format(
    profile.wearInfos[1].bigSealLevel, cached(job1).bigSealLevel, before, (visible()), oldSequence, newSequence,
    #waiter.waitMsgTable))
  settled(1, 5)
  equal(#sounds, beforeSounds, "older response played no sound in the new window")
  equal(store.revision(), beforeRevision, "delivery did not save or consume")
  local receipts = profile.processed_transactions
  equal(receipts["seal:SealBigLevelupReq:1:" .. oldSequence].result.info.bigSealLevel, 4, "old receipt preserved")
  equal(receipts["seal:SealBigLevelupReq:1:" .. newSequence].result.info.bigSealLevel, 5, "new receipt preserved")
elseif case == "installation" then
  assert(install, "offline original-window adapter is missing")
  window.OnClose()
  local nativeLookup = GTween.GetTween
  GTween.GetTween = nil
  local installed, diagnostic = pcall(install, window)
  equal(installed, false, "installation needs the native progress lookup")
  assert(diagnostic:find("native progress tween lookup is unavailable", 1, true))
  GTween.GetTween = nativeLookup
  install(window)
  local onClose, onShown, onHide = window.OnClose, window.OnShown, window.OnHide
  install(window)
  equal(window.OnClose, onClose, "install is idempotent (close)")
  equal(window.OnShown, onShown, "install is idempotent (shown)")
  equal(window.OnHide, onHide, "install is idempotent (hide)")
  open()
  click()
  advance(clock + 1)
  settled(1, 4)
else
  error("unknown case " .. tostring(case))
end
print("OFFLINE_SEAL_UI_OK " .. case)
