local M = {}

local function slot(fn, name)
  assert(type(fn) == "function", "OfflineSealUI: missing Lua closure for " .. name)
  for index = 1, math.huge do
    local key, value = debug.getupvalue(fn, index)
    assert(key, "OfflineSealUI: original SealWindow is missing upvalue " .. name)
    if key == name then return {fn = fn, index = index}, value end
  end
end

local function read(ref)
  local _, value = debug.getupvalue(ref.fn, ref.index)
  return value
end

local function write(ref, value)
  debug.setupvalue(ref.fn, ref.index, value)
end

function M.install(window)
  assert(type(window) == "table", "OfflineSealUI: original SealWindow did not return its module")
  if window._offlineSealUI then return end
  assert(debug and debug.getupvalue and debug.setupvalue and debug.upvaluejoin,
    "OfflineSealUI: Lua closure inspection is unavailable")
  local _, selectTab = slot(window.UpdateInfo, "SelectTab")
  local refreshSlot, refresh = slot(selectTab, "RefreshMainSealPanel")
  local attrSlot, refreshAttributes = slot(refresh, "RefreshAttributeAdditions")
  local playSlot, play = slot(refresh, "PlayMainSealLevelUpAnimation")
  local envSlot, game = slot(refresh, "_ENV")
  local uiSlot = slot(refresh, "uis")
  local jobSlot = slot(refresh, "selectedTabIndex")
  local pageSlot = slot(refresh, "selectedMainSealTabIndex")
  local tweenSlot = slot(play, "levelUpTweener")
  local waitSlot = slot(refresh, "waitMsg")
  local tweenProperties = game.CS and game.CS.FairyGUI.TweenPropType
  local progressProperty = tweenProperties and tweenProperties.Progress
  assert(progressProperty ~= nil and game.GTween and game.GTween.GetTween,
    "OfflineSealUI: native progress tween lookup is unavailable")

  local view, rendering, deferred, hidden
  local watchedUI, detachController
  local function nativeProgress(owner)
    local ok, tween = pcall(game.GTween.GetTween, owner.bar, progressProperty)
    assert(ok, "OfflineSealUI: cannot query the native seal progress tween: " .. tostring(tween))
    return tween
  end

  local function isCurrent(owner)
    return owner and view == owner and not hidden and read(uiSlot) == owner.ui
      and read(jobSlot) == owner.job and read(pageSlot) == owner.page
  end

  local function invalidate()
    local old = view
    view = nil -- Retire the generation before cancelling native callbacks.
    write(waitSlot, false)
    if not old then return end
    if old.check then game.LeanTween.cancel(old.check) end
    if old.popup then
      game.LeanTween.cancel(old.popup)
      old.ui.root.touchable = true
    end
    if old.detachGesture then old.detachGesture() end
    if read(tweenSlot) then
      local native = nativeProgress(old)
      write(tweenSlot, nil)
      if native then native:Kill(false) end
    end
    if old.transition.playing then old.transition:Stop(false, false) end
  end

  local function discardCancelledTween(owner)
    local native = nativeProgress(owner)
    if not native and read(tweenSlot) then write(tweenSlot, nil) end
    return native
  end

  local function render(owner, unlockEffect)
    rendering = owner
    refresh(owner.job, owner.page, unlockEffect)
    rendering = nil
  end

  local function requestRefresh(owner)
    if not isCurrent(owner) or owner.check then return end
    -- Both the progress completion and repeated Transition.Play may call back synchronously.
    owner.check = game.LeanTween.delayedCall(0.001, function()
      owner.check = nil
      if not isCurrent(owner) then return end
      if discardCancelledTween(owner) or owner.transition.playing then
        requestRefresh(owner)
        return
      end
      if owner.request and owner.request.replied then
        write(waitSlot, false)
        owner.request = nil
      end
      render(owner)
      refreshAttributes(owner.job)
    end).id
  end

  local function deferRender(owner, callback, ...)
    local previous = deferred
    deferred = owner
    local ok, result = pcall(callback, ...)
    deferred = previous
    if not ok then error(result, 0) end
  end

  local function refreshPanel(job, page, unlockEffect)
    if deferred then
      requestRefresh(deferred)
      return
    end
    local ui = read(uiSlot)
    if hidden or not ui then return end
    if ui ~= watchedUI then
      if detachController then detachController() end
      local change = ui.Main.c1Ctr.onChanged
      local onChanged = function() if read(uiSlot) == ui then invalidate() end end
      change:Add(onChanged)
      detachController = function() change:Remove(onChanged) end
      watchedUI = ui
    end
    job, page = job or read(jobSlot), page or read(pageSlot) or 1
    local previous = view
    if previous and previous.ui == ui and previous.job == job and previous.page == page then
      if not unlockEffect and (discardCancelledTween(previous) or previous.transition.playing) then
        requestRefresh(previous)
        return
      end
    else
      invalidate()
      local bar = ui.Main.SealRegion.LevelRegion.ExpProgressBar
      local transition = bar:GetTransition("up")
      assert(transition and type(transition.playing) == "boolean",
        "OfflineSealUI: native seal level transition is unavailable")
      view = {ui = ui, job = job, page = page, bar = bar, transition = transition,
        jobId = game.SealData.GetSealJobConfigs()[job].job}
    end
    render(view, unlockEffect)
    if previous ~= view then refreshAttributes(job) end
  end

  local function bindGesture(button)
    local owner = assert(rendering, "OfflineSealUI: seal gesture bound outside the panel renderer")
    local gesture = game.LongPressGesture.GetLongPressGesture(button)
    if not owner.detachGesture then
      local function onEnd()
        if isCurrent(owner) then owner.touch = nil end
      end
      gesture.onEnd:Add(onEnd)
      owner.detachGesture = function() gesture.onEnd:Remove(onEnd) end
    end
    -- Preserve the original callbacks and their target calculation across a same-view redraw.
    local proxy = {
      onBegin = {Set = function(_, begin)
        gesture.onBegin:Set(function(context)
          if not isCurrent(owner) then return end
          local info = game.SealData.GetEquippedSealsInfoByJob(owner.jobId)
          owner.touch = {target = math.max(1, info.bigSealLevel)}
          begin(context)
        end)
      end},
      onAction = {Set = function(_, action)
        local target = slot(action, "targetLevel")
        gesture.onAction:Set(function(context)
          local touch = owner.touch
          if not isCurrent(owner) or not touch or touch.failed then return end
          write(target, touch.target)
          action(context)
          touch.target = read(target)
        end)
      end},
    }
    return setmetatable(proxy, {__newindex = function(_, key, value) gesture[key] = value end})
  end

  local function sendGrowth(name, payload, callback)
    local owner = view
    if not isCurrent(owner) or payload.job ~= owner.jobId then return end
    local request = {touch = owner.touch}
    owner.request = request
    game.Net.Send(game.Proto.MsgName[name], payload, function(response)
      if not isCurrent(owner) or owner.request ~= request then
        -- The original response listener has already saved its job's data.
        if view and view.jobId == payload.job then requestRefresh(view) end
        return
      end
      request.replied = true
      deferRender(owner, callback, response)
      if not read(waitSlot) and owner.request == request then owner.request = nil end
      requestRefresh(owner)
    end, function()
      if not isCurrent(owner) or owner.request ~= request then return end
      owner.request = nil
      write(waitSlot, false)
      if request.touch and owner.touch == request.touch then request.touch.failed = true end
      requestRefresh(owner)
    end)
  end

  -- Give only the original main-seal renderer and its closures this environment.
  -- The original SealService listeners and other callers keep their original globals.
  local scoped = setmetatable({
    LongPressGesture = {GetLongPressGesture = bindGesture},
    SealService = {
      MainSealLevelUpReq = function(job, level, callback)
        sendGrowth("SealBigLevelupReq", {job = job, toLevel = level}, callback)
      end,
      MainSealBreakthroughReq = function(job, callback)
        sendGrowth("SealBigQualityUpReq", {job = job}, callback)
      end,
      MainSealAmplifyReq = function(job, callback)
        sendGrowth("SealBigAddUpReq", {job = job}, callback)
      end,
    },
    LeanTween = {delayedCall = function(delay, callback)
      local owner = assert(deferred, "OfflineSealUI: breakthrough popup outside a seal response")
      local timer = game.LeanTween.delayedCall(delay, function()
        owner.popup = nil
        if isCurrent(owner) then callback() end
      end)
      owner.popup = timer.id
      return timer
    end},
  }, {__index = game})
  local function environmentAnchor() return scoped end
  debug.upvaluejoin(refresh, envSlot.index, environmentAnchor, 1)

  write(refreshSlot, refreshPanel)
  write(attrSlot, function(job)
    if deferred then requestRefresh(deferred) else refreshAttributes(job) end
  end)
  write(playSlot, function(job, oldLevel, level, threshold, callback, ...)
    local owner = view
    if not isCurrent(owner) then return false end
    discardCancelledTween(owner)
    local started = play(job, oldLevel, level, threshold, function()
      if not isCurrent(owner) then return end
      deferRender(owner, callback)
      requestRefresh(owner)
    end, ...)
    if started then requestRefresh(owner) end
    return started
  end)

  local onInit, onShown, onHide, onClose, handleMessage =
    window.OnInit, window.OnShown, window.OnHide, window.OnClose, window.HandleMessage
  function window.OnInit(...)
    invalidate()
    hidden = false
    return onInit(...)
  end
  function window.OnHide(...)
    hidden = true
    invalidate()
    if onHide then return onHide(...) end
  end
  function window.OnShown(...)
    local wasHidden = hidden
    hidden = false
    onShown(...)
    if wasHidden and not view and read(uiSlot) and read(jobSlot) then
      refreshPanel(read(jobSlot), read(pageSlot))
    end
  end
  function window.OnClose(...)
    hidden = true
    invalidate()
    if detachController then detachController() end
    watchedUI, detachController = nil, nil
    return onClose(...)
  end
  function window.HandleMessage(...)
    local job = read(jobSlot)
    handleMessage(...)
    if job ~= read(jobSlot) then invalidate() end
  end
  window._offlineSealUI = true
end

return M
