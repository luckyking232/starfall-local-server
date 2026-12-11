local hooks = require("OfflineHistoricalMiniGameUI")
local WorldBoss = require("OfflineWorldBoss")
local UI = {}

local function cell(fn, name)
  local _, value = hooks.upvalue(fn, name)
  return value
end

function UI.new(boss, refreshCache, warn)
  local ui, panels, installers = {}, {}, {}
  local installed = setmetatable({}, {__mode = "k"})
  local serial = 0

  local function opening(name)
    local _, version = boss.selection()
    serial = serial + 1
    local token = {name = name, id = serial, version = version}
    panels[name] = token
    return token
  end

  local function alive(token)
    if not token or panels[token.name] ~= token then return false end
    local _, version = boss.selection()
    return token.version == version
  end

  local function guarded(token, callback)
    return function(...)
      if alive(token) then return callback(...) end
    end
  end

  local function viewBridge(bridge, token, method)
    return setmetatable({[method] = function(_, package, component, ready, ...)
      return bridge[method](bridge, package, component, guarded(token, ready), ...)
    end}, {__index = bridge})
  end

  function ui.capture(request)
    local _, version = boss.selection()
    local owner, params
    if request == "PrepareBattleReq" or request == "SaveStagePrepareInfoReq" then
      owner = panels.FormationWindow
    elseif request == "GetStagePrepareInfoReq" then
      owner = panels.WorldBossWindow
      params = FormationMgr and FormationMgr.cacheFormationParams
    elseif request == "GetWorldBossAllInfoReq" or request == "GetWorldBossRankReq" or request == "GetWorldBossScheduleReq" then
      local top = UIMgr and UIMgr.GetTopWindow and UIMgr:GetTopWindow()
      for _, key in ipairs({"RankingWindow", "ScheduleWindow", "WorldBossWindow"}) do
        local config = WinResConfig and WinResConfig[key]
        if config and config.name == top then owner = panels[key]; break end
      end
      owner = owner or panels.WorldBossWindow
    end
    return {owner = owner, id = owner and owner.id or 0, version = version, params = params, request = request}
  end

  function ui.current(context)
    local _, version = boss.selection()
    return context.version == version and (not context.owner or alive(context.owner))
      and (not context.params or FormationMgr.cacheFormationParams == context.params)
  end

  function ui.request_failed(context)
    if not ui.current(context) then return end
    if context.request == "PrepareBattleReq" and context.owner and context.owner.params then
      context.owner.params.inBattle = false
    elseif context.request == "GetWorldBossRankReq" and WorldBossMgr then
      WorldBossMgr.ClearPlayerRankCache()
    end
  end

  local function guardLifecycle(install, window, name)
    local init, close = window.OnInit, window.OnClose
    install.stage_field(window, "OnInit", function(bridge, ...)
      return init(viewBridge(bridge, opening(name), "SetViewAsync"), ...)
    end)
    install.stage_field(window, "OnClose", function(...)
      panels[name] = nil
      return close(...)
    end)
  end

  function installers.WorldBossWindow(window, install)
    local name = "WorldBossWindow"
    local init, close, update, buttons = window.OnInit, window.OnClose, window.UpdateInfo, window.InitBtn
    local function main()
      local uis = cell(update, "uis")
      return uis and uis.Main
    end
    local function after(delay, callback)
      return LeanTween.delayedCall(delay, guarded(panels[name], callback))
    end
    local function request(original, callback)
      return original(guarded(panels[name], callback))
    end
    local services = setmetatable({
      GetWorldBossScheduleReq = function(callback) return request(WorldBossService.GetWorldBossScheduleReq, callback) end,
      GetWorldBossAllInfoReq = function(callback) return request(WorldBossService.GetWorldBossAllInfoReq, callback) end,
    }, {__index = function(_, key) return WorldBossService[key] end})
    local manager = setmetatable({
      RequireRankInfo = function(index, callback)
        return WorldBossMgr.RequireRankInfo(index, guarded(panels[name], callback))
      end,
    }, {__index = function(_, key) return WorldBossMgr[key] end})
    local environment = {LeanTween = setmetatable({delayedCall = after}, {__index = function(_, key) return LeanTween[key] end}),
      WorldBossService = services, WorldBossMgr = manager}
    install.stage_environment(update, environment, _G)
    install.stage_environment(buttons, environment, _G)

    local _, animation = hooks.upvalue(update, "SetBossSpineAnimation")
    install.stage_upvalue(update, hooks.upvalue(update, "SetBossSpineAnimation"), function(track, anim, loop, callback, fade)
      return animation(track, anim, loop, callback and guarded(panels[name], callback), fade)
    end)
    local _, loadEffect = hooks.upvalue(update, "LoadEffect")
    install.stage_upvalue(update, hooks.upvalue(update, "LoadEffect"), function(...)
      local holder, effect = loadEffect(...)
      local token = panels[name]
      if token and effect then token.effects[#token.effects + 1] = {holder, effect} end
      return holder, effect
    end)
    local function discard(token)
      if not token then return end
      local objects = cell(update, "gameObjects")
      if objects then
        for _, object in ipairs(objects) do
          if not IsNil(object) then ResourceManager.DestroyGameObject(object) end
        end
        table.clear(objects)
      end
      local _, parts = hooks.upvalue(animation, "spine_parts")
      if parts then table.clear(parts) end
      for _, pair in ipairs(token.effects) do
        if not IsNil(pair[2]) then
          if not IsNil(pair[1]) then pair[1]:SetNativeObject(nil) end
          ResourceManager.DestroyGameObject(pair[2])
        end
      end
      debug.setupvalue(buttons, hooks.upvalue(buttons, "tweenId"), nil)
    end
    install.stage_field(window, "OnInit", function(bridge, ...)
      local previous = panels[name]
      panels[name] = nil
      if previous then discard(previous); close() end
      local token = opening(name)
      token.effects = {}
      refreshCache()
      return init(viewBridge(bridge, token, "SetViewAsync"), ...)
    end)
    install.stage_field(window, "OnClose", function(...)
      local token = panels[name]
      panels[name] = nil
      discard(token)
      return close(...)
    end)

    local refreshSeason = function()
      local active = main()
      active.typeCtr.selectedIndex = 1
      active.Time.TimeTxt.text = WorldBoss.LABEL .. " · 第" .. boss.selection() .. "期　切换"
    end
    local _, refreshPlayer = hooks.upvalue(update, "RefreshPlayerRankInfo")
    install.stage_upvalue(update, hooks.upvalue(update, "RefreshSeasonInfo"), refreshSeason)
    install.stage_upvalue(update, hooks.upvalue(update, "RefreshPlayerRankInfo"), function(...)
      refreshPlayer(...)
      main().RankInfo.Info1.RankNumber.root.visible = false
    end)
    local _, rowRenderer = hooks.upvalue(update, "PlayerRankItemRenderer")
    install.stage_upvalue(update, hooks.upvalue(update, "PlayerRankItemRenderer"), function(index, item)
      rowRenderer(index, item)
      item:GetChild("RankNumber").visible = false
    end)
    local _, rewardRenderer = hooks.upvalue(update, "RewardItemRenderer")
    install.stage_upvalue(update, hooks.upvalue(update, "RewardItemRenderer"), function(index, item)
      rewardRenderer(index, item)
      item:GetChild("Red").visible = false
    end)

    install.stage_field(window, "UpdateInfo", function(...)
      update(...)
      local active = main()
      active.RankInfo.RankTxt.visible = false
      active.RankInfo.Empty.WordTxt.text = "暂无本地成绩"
      UIUtil.SetMoveText(active.RightInfo.Info3.MoveWord.root, WorldBoss.DEFERRED)
      refreshSeason()
    end)
    install.stage_field(window, "InitBtn", function(...)
      buttons(...)
      local text = main().Time.TimeTxt
      text.touchable = true
      local owner = panels[name]
      local function select(phase)
        local ok, changed = pcall(boss.select, phase)
        if not ok then warn(tostring(changed)); return end
        if changed then
          refreshCache()
          UIMgr:CloseWindow(WinResConfig.WorldBossWindow.name)
          OpenWindow(WinResConfig.WorldBossWindow.name)
        end
      end
      text.onClick:Set(guarded(owner, function()
        local phase = boss.selection()
        local previous, nextPhase = (phase + 7) % 9 + 1, phase % 9 + 1
        MessageBox.Show(("%s\n当前第%d期，共9期"):format(WorldBoss.LABEL, phase),
          {titleText = "第" .. nextPhase .. "期", subTitleText = "下一期", touchCallback = guarded(owner, function() select(nextPhase) end)},
          {titleText = "第" .. previous .. "期", subTitleText = "上一期", touchCallback = guarded(owner, function() select(previous) end)})
      end))
    end)
  end

  function installers.FormationWindow(window, install)
    local name = "FormationWindow"
    local init, close, click = window.OnInit, window.OnClose, window.ClickBattle
    install.stage_field(window, "OnInit", function(bridge, ...)
      panels[name] = nil
      local params = bridge.argTable and bridge.argTable[1]
      if not params or params.sceneType ~= WorldBoss.SCENE then return init(bridge, ...) end
      local token = opening(name)
      token.params = params
      return init(viewBridge(bridge, token, "SetView"), ...)
    end)
    install.stage_field(window, "OnClose", function(...)
      panels[name] = nil
      return close(...)
    end)
    install.stage_field(window, "ClickBattle", function(...)
      local owner = panels[name]
      if not owner then return click(...) end
      local show = MessageBox.Show
      MessageBox.Show = function(text, yes, ...)
        local callback = yes.touchCallback
        yes.touchCallback = guarded(owner, callback)
        return show(text, yes, ...)
      end
      local ok, failure = pcall(click, ...)
      MessageBox.Show = show
      if not ok then error(failure, 0) end
    end)
  end

  function installers.ScheduleWindow(window, install)
    guardLifecycle(install, window, "ScheduleWindow")
    local service = setmetatable({GetFeatureScheduleReq = function(callback)
      return ScheduleService.GetFeatureScheduleReq(guarded(panels.ScheduleWindow, callback))
    end}, {__index = function(_, key) return ScheduleService[key] end})
    install.stage_environment(window.Update, {ScheduleService = service}, _G)
    install.stage_field(window, "ShowWorldBoss", function(info, tips)
      if not info or not EnterClampUtil.WhetherToEnter(FEATURE_ENUM.WORLD_BOSS, false) then
        ChangeUIController(tips, "lock", 0)
        return
      end
      ChangeUIController(tips, "lock", 3)
      ChangeUIController(tips, "reward", 0)
      ChangeUIController(tips, "GuildBoss", 0)
      UIUtil.SetText(tips:GetChild("TimeOpen"), WorldBoss.LABEL, "WordTxt")
      UIUtil.SetText(tips:GetChild("Ing"), "第" .. info.schedule.phase .. "期", "WordTxt")
      local owner = panels.ScheduleWindow
      tips.onClick:Set(guarded(owner, function()
        window.ShowTips(guarded(owner, function()
          if EnterClampUtil.WhetherToEnter(FEATURE_ENUM.WORLD_BOSS) then OpenWindow(WinResConfig.WorldBossWindow.name) end
        end))
      end))
    end)
  end

  function installers.RankingWindow(window, install)
    guardLifecycle(install, window, "RankingWindow")
    local update = window.UpdateInfo
    local tabs = cell(cell(update, "RefreshTablist"), "TAB_LIST")
    local bossTab = tabs[6]
    local refreshAndScroll = cell(bossTab.onClick, "RefreshSelectedPanelAndScrollToTop")
    local refresh = cell(refreshAndScroll, "RefreshSelectedPanel")
    local render = cell(update, "RankInfoItemRenderer")
    local function isBoss() return cell(refresh, "selectedIndex") == 6 end
    local actor = setmetatable({GetOtherDetailInfoReq = function(uin, callback)
      if isBoss() and uin == ActorData.GetUin() then
        return OpenWindow(WinResConfig.ActorInfoWindow.name)
      end
      return ActorService.GetOtherDetailInfoReq(uin, callback)
    end}, {__index = function(_, key) return ActorService[key] end})
    install.stage_environment(refresh, {ActorService = actor}, _G)
    install.stage_environment(render, {ActorService = actor}, _G)
    install.stage_upvalue(refreshAndScroll, hooks.upvalue(refreshAndScroll, "RefreshSelectedPanel"), function(...)
      refresh(...)
      local active = cell(refresh, "uis").Main
      for index = 1, 3 do
        active.Region["Rank" .. index].root:GetChild("Number").visible = not isBoss()
      end
      if isBoss() then
        active.Info.WordTxt.text = "本地成绩"
        local damage = WorldBossData.GetPlayerRankInfoAt(1)
        active.Info.Info1.NumberTxt.text = damage and string.formatNum(damage.damage, 3) or "暂无成绩"
        active.RankEmpty.WordTxt.text = "暂无本地成绩"
      end
    end)
    install.stage_upvalue(update, hooks.upvalue(update, "RankInfoItemRenderer"), function(index, item)
      render(index, item)
      item:GetChild("PlayerRankTips"):GetChild("Number").visible = not isBoss()
    end)
    install.stage_field(window, "UpdateInfo", function(...)
      bossTab.title = "噩梦投影 · 本地成绩"
      return update(...)
    end)
    install.stage_field(bossTab, "onClick", function()
      if not EnterClampUtil.WhetherToEnter(FEATURE_ENUM.RANK_LIST_WORLD_BOSS, true) then return end
      ld("WorldBoss")
      debug.setupvalue(refresh, hooks.upvalue(refresh, "selectedIndex"), 6)
      local owner = panels.RankingWindow
      WorldBossService.GetWorldBossRankReq(0, guarded(owner, function()
        if isBoss() then refreshAndScroll() end
      end))
    end)
  end

  function installers.WorldBossRankRewardWindow(window, install)
    guardLifecycle(install, window, "WorldBossRankRewardWindow")
    local update = window.UpdateInfo
    install.stage_field(window, "UpdateInfo", function(...)
      update(...)
      local main = cell(update, "uis").Main
      main.Title.WordTxt.text = "原配置第1期奖励预览 · 本地不发放"
      main.Info.WordTxt.text = "原期榜和邮件规则待核对"
      main.Info.NumberTxt.visible = false
    end)
  end

  function ui.install(name, window)
    if installed[window] or not installers[name] then return end
    local install = hooks.installation("世界 BOSS")
    installers[name](window, install)
    install.apply()
    installed[window] = true
  end
  return ui
end

return UI
