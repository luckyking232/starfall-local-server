local ArenaUI = {}
local hooks = require("OfflineHistoricalMiniGameUI")
local LABEL = "本地 NPC 对练 · 不计场次、不参与排位"
local DEFERRED = "原计次与排位结算待核对"
local DESCRIPTION = "本地 NPC · 固定练习阵容 · 模板 50300101"
local REQUEST_PANEL = {
  GetBattleRecordReq = "ArenaRecordWindow",
  GetOtherCardInfoReq = "FormationCardTipsWindow",
  GetOtherDetailInfoReq = "ArenaRankWindow",
}

local function cell(fn, name)
  local _, value = hooks.upvalue(fn, name)
  return value
end

local function open(name)
  local config = WinResConfig and WinResConfig[name]
  return config and UIMgr:IsWindowOpen(config.name)
end

local function warn(reason)
  if FloatTipsUtil and FloatTipsUtil.ShowWarnTips then FloatTipsUtil.ShowWarnTips(reason) end
end

function ArenaUI.new(arena)
  local ui = {}
  local context, previousInfo, previousRank, delivery, formationOpening
  local serial = 0
  local panels = {}
  local installed = setmetatable({}, {__mode = "k"})
  local services = setmetatable({}, {__mode = "k"})

  local function nextId()
    serial = serial + 1
    return serial
  end

  function ui.scope() return context end
  function ui.current(owner, choice, confirmation)
    return owner == context and owner and choice == owner.choice and confirmation == owner.confirmation
  end

  function ui.enter()
    if not context then
      context = {id = nextId()}
      previousInfo, previousRank = ArenaData.Info, ArenaData.Rank
    end
    return context
  end

  function ui.leave(reason)
    if not context then return end
    context = nil
    if ui.cancel then ui.cancel(reason or "本地对练已离开") end
    panels = {}
    formationOpening = nil
    ArenaData.Info, ArenaData.Rank = previousInfo, previousRank
    previousInfo, previousRank = nil, nil
  end

  local function formationVisible(opening)
    return opening and opening == formationOpening and opening.params == opening.current()
      and open("FormationWindow") == true
  end
  function ui.formation_open(confirmation) return formationVisible(confirmation.formation) end
  function ui.record_open() return context and open("ArenaRecordWindow") == true end

  function ui.select(data)
    if not context then return false end
    local ok, choice = pcall(arena.choice, data.rank, nextId())
    if not ok or choice.npcUin ~= data.info.uin then
      warn("本地对练对手已变化，请刷新后重新选择")
      return false
    end
    if ui.cancel then ui.cancel("已选择其他本地对练目标") end
    context.choice, context.confirmation = choice, nil
    return true
  end

  function ui.confirm(owner, choice, formation)
    if not ui.current(owner, choice, nil) or not choice or not formationVisible(formation) then return false end
    owner.confirmation = {id = nextId(), formation = formation}
    return true
  end

  function ui.leave_formation()
    if not context then return end
    if ui.cancel then ui.cancel("已退出本地对练布阵") end
    context.choice, context.confirmation = nil, nil
  end

  function ui.request_panel(name)
    local panel = REQUEST_PANEL[name]
    if panel then return {name = panel, id = panels[panel]} end
  end

  function ui.panel_current(panel)
    return not panel or panels[panel.name] == panel.id and (not panel.id or open(panel.name))
  end

  function ui.deliver(owner, callback)
    local before = delivery
    delivery = {context = owner, choice = owner.choice, confirmation = owner.confirmation}
    local ok, failure = pcall(callback)
    delivery = before
    if not ok then error(failure, 0) end
  end

  local function installServiceGuards()
    local service = ArenaService
    if not service or services[service] then return end
    local install = hooks.installation("本地竞技原服务")
    local function guarded_load(name, callback)
      local origin = delivery
      if not origin then return ld(name, callback) end
      return ld(name, function(...)
        if ui.current(origin.context, origin.choice, origin.confirmation) then callback(...) end
      end)
    end
    install.stage_environment(service.ArenaGetOpponentFormationRsp, {ld = guarded_load}, _G)
    install.stage_environment(service.ArenaGetAllDefenseRsp, {ld = guarded_load}, _G)
    if RedDotArena then
      local show = RedDotArena.ShowHome
      install.stage_field(RedDotArena, "ShowHome", function(...)
        if context then return false end
        return show(...)
      end)
    end
    install.apply()
    services[service] = true
  end

  local function enterPractice(jump)
    ld("Arena", function()
      if jump then JumpToWindow(WinResConfig.ArenaWindow.name)
      else OpenWindow(WinResConfig.ArenaWindow.name) end
    end)
  end

  local installers = {}

  local function initView(name, init, bridge, ...)
    local owner, opening = context, nextId()
    panels[name] = opening
    -- The native bridge may deliver readiness after the original OnClose.
    local proxy = setmetatable({SetViewAsync = function(_, package, component, ready, ...)
      return bridge:SetViewAsync(package, component, function(...)
        if context == owner and panels[name] == opening then return ready(...) end
      end, ...)
    end}, {__index = bridge})
    return init(proxy, ...)
  end

  function installers.ArenaWindow(window, install)
    local init, close, start = window.OnInit, window.OnClose, window.StartBattle
    local updateText, initButtons = window.UpdateTextDisplay, window.InitBtn
    local mainInit, refresh = window.Init, window.RefreshTextInfo
    local getEnemy = GetArena_EnemyInfoBtnUis
    local function main()
      local tree = cell(updateText, "uis")
      return tree and tree.Main
    end
    install.stage_field(window, "OnInit", function(bridge, ...)
      installServiceGuards()
      if panels.ArenaWindow then ui.leave() end
      ui.enter()
      local ok, failure = pcall(initView, "ArenaWindow", init, bridge, ...)
      if not ok then ui.leave(); error(failure, 0) end
      return failure
    end)
    install.stage_field(window, "OnClose", function(...)
      ui.leave()
      return close(...)
    end)
    install.stage_field(window, "StartBattle", function(data)
      if not context then return start(data) end
      if ui.select(data) then ArenaService.ArenaGetOpponentFormationReq(data.rank) end
    end)
    install.stage_field(window, "RefreshTextInfo", function(...)
      if not context then return refresh(...) end
      local components = main()
      components.MyRank.RankTxt.visible = false
      components.MyRank.WordTxt.text = DEFERRED
      components.MyRank.c1Ctr.selectedIndex = 1
      components.BuyNumberBtn.visible = false
      components.Time.WordTxt.text = LABEL
      ChangeController(components.Time.c1Ctr, 1)
      UIUtil.SetBtnText(components.RankBtn, "本地 NPC", "NPC")
      UIUtil.SetBtnText(components.RecordBtn, "本地对练战绩", "Practice Records")
    end)
    install.stage_field(window, "InitBtn", function(...)
      initButtons(...)
      if not context then return end
      local components = main()
      components.RefreshBtn.onClick:Set(ArenaService.ArenaGetMatchReq)
    end)
    for _, name in ipairs({"ShowBuyNum", "ShowCD", "IsNewSeason", "CheckNewSeasonTime", "InitRedDot"}) do
      local original = window[name]
      install.stage_field(window, name, function(...)
        if not context then return original(...) end
      end)
    end
    install.stage_environment(mainInit, {ArenaMgr = setmetatable({
      CheckTime = function() return context ~= nil or ArenaMgr.CheckTime() end,
    }, {__index = ArenaMgr})}, _G)
    install.stage_environment(window.UpdateEnemy, {GetArena_EnemyInfoBtnUis = function(item)
      local enemy = getEnemy(item)
      if context and enemy then enemy.EnemyRank.root.visible = false end
      return enemy
    end}, _G)
    install.stage_environment(window.HandleMessage, {LeanTween = {
      delayedCall = function(delay, callback)
        local owner = context
        return LeanTween.delayedCall(delay, function()
          if owner == context then callback() end
        end)
      end,
    }}, _G)
  end

  function installers.FormationWindow(window, install)
    local click, init, close = window.ClickBattle, window.OnInit, window.OnClose
    local function params() return cell(click, "formationParam") end
    local confirmAtSend
    install.stage_environment(click, {
      MessageBox = {Show = function(text, yes, ...)
        local accept = confirmAtSend
        if accept then
          local original = yes.touchCallback
          yes.touchCallback = function()
            if accept() then original() end
          end
        end
        return MessageBox.Show(text, yes, ...)
      end},
      BattleService = {PrepareBattleReq = function(...)
        if not confirmAtSend or confirmAtSend() then return BattleService.PrepareBattleReq(...) end
      end},
    }, _G)
    local function isPractice()
      local info = params()
      return context and info and info.sceneType == 5 and not info.friendDefense
    end
    install.stage_field(window, "OnInit", function(bridge, ...)
      local info = bridge.argTable and bridge.argTable[1]
      formationOpening = context and info and info.sceneType == 5 and not info.arenaDefense and not info.friendDefense
        and {params = info, current = params} or nil
      return init(bridge, ...)
    end)
    install.stage_field(window, "ClickBattle", function(...)
      if not isPractice() or params().arenaDefense then return click(...) end
      local owner, choice, formation = context, context.choice, formationOpening
      if not choice or owner.confirmation then warn("请返回并重新选择本地对练对手") return end
      if window.GetEmbattledCardCount() == 0 then return click(...) end
      MessageBox.Show(LABEL .. "\n" .. DESCRIPTION, {touchCallback = function()
        if not formationVisible(formation) or not ui.current(owner, choice, nil) then return end
        local before = confirmAtSend
        confirmAtSend = function() return ui.confirm(owner, choice, formation) end
        local ok, failure = pcall(click)
        confirmAtSend = before
        if not ok then
          if owner.confirmation then ui.leave_formation() end
          error(failure, 0)
        end
      end}, {})
    end)
    install.stage_field(window, "OnClose", function(...)
      local practice = isPractice()
      formationOpening = nil
      local ok, result = pcall(close, ...)
      if practice then ui.leave_formation() end
      if not ok then error(result, 0) end
      return result
    end)
  end

  function installers.AdventureWindow(window, install)
    local click, render, refresh, season = window.ItemClick, window.RefreshArenaMapItem, window.RefreshArenaInfo,
      window.ShowSeasonTime
    install.stage_field(window, "ItemClick", function(...)
      if AdventureMgr.curType == AdventureType.ARENA then return enterPractice(false) end
      return click(...)
    end)
    local function paint(map)
      local start = map:GetChild("ArenaStartBtn")
      if start then
        UIUtil.SetBtnText(start, "本地 NPC 对练", "Local Practice")
        start.onClick:Set(window.ItemClick)
      end
      local rank, time = map:GetChild("ArenaRank"), map:GetChild("ArenaTime")
      if rank then rank.visible = false end
      if time then
        ChangeUIController(time, "c1", 1)
        UIUtil.SetText(time, LABEL, "WordTxt")
      end
    end
    install.stage_field(window, "RefreshArenaMapItem", function(map, ...)
      render(map, ...)
      paint(map)
    end)
    install.stage_field(window, "RefreshArenaInfo", function(index)
      local map = cell(refresh, "chapterTypeMap")[index]
      window.LoadBgEffect(AdventureType.ARENA, index)
      ChangeUIController(map, "c1", 1)
      paint(map)
    end)
    install.stage_field(window, "ShowSeasonTime", function(...)
      if AdventureMgr.curType ~= AdventureType.ARENA then return season(...) end
    end)
  end

  function installers.CurrencyReturnWindow(window, install)
    install.stage_field(window, "jumpArena", enterPractice)
  end

  function installers.ScheduleWindow(window, install)
    local original = window.InitDaily
    local dependencies = {}
    install.stage_environment(original, dependencies, _G)
    install.stage_field(window, "InitDaily", function(...)
      local objectFactory = UIMgr
      local day
      dependencies.UIMgr = setmetatable({CreateObject = function(_, packageName, resourceName)
        local object = objectFactory:CreateObject(packageName, resourceName)
        if packageName == "Schedule" and resourceName == "RightModule1" then day = object end
        return object
      end}, {__index = objectFactory})
      local schedule = ScheduleData
      dependencies.ScheduleData = setmetatable({GetInfo = function()
        local value = schedule.GetInfo()
        if not value then return end
        local view = {}
        for key, row in pairs(value) do if key ~= "arena" then view[key] = row end end
        return view
      end}, {__index = schedule})
      original(...)
      if not day then return end
      local list = day:GetChild("ModuleList")
      local renderer = list.itemRenderer
      if not renderer then return end
      list.itemRenderer = function(index, item)
        if index ~= 2 or not EnterClampUtil.WhetherToEnter(FEATURE_ENUM.ADVENTURE_ARENA, false) then
          return renderer(index, item)
        end
        local row = item:GetChild("Arena")
        UIUtil.SetText(row, "本地 NPC 对练", "NameTxt")
        ChangeUIController(item, "c1", 6)
        ChangeUIController(row, "lock", 3)
        ChangeUIController(row, "reward", 0)
        UIUtil.SetText(row:GetChild("Rank"), DEFERRED, "WordTxt")
        UIUtil.SetText(row:GetChild("Progress"), "不计场次、不参与排位", "WordTxt")
        UIUtil.SetText(row:GetChild("Progress"), "", "NumberTxt")
        row.onClick:Set(function() window.ShowTips(function() enterPractice(false) end) end)
      end
      local count = list.numItems
      list.numItems = 0
      list.numItems = count
      list:ResizeToFit()
    end)
  end

  local function trackPanel(name, window, install)
    local init, close = window.OnInit, window.OnClose
    install.stage_field(window, "OnInit", function(bridge, ...)
      return initView(name, init, bridge, ...)
    end)
    install.stage_field(window, "OnClose", function(...)
      panels[name] = nil
      return close(...)
    end)
  end

  function installers.ArenaRankWindow(window, install)
    trackPanel("ArenaRankWindow", window, install)
    local render, labels = window.RefreshRankItem, window.UpdateTextDisplay
    install.stage_field(window, "UpdateTextDisplay", function(...)
      labels(...)
      if not context then return end
      local tree = cell(labels, "uis")
      ArenaMgr.UpdateText(tree.Main.Title, "本地 NPC 名单", "Practice NPCs", DESCRIPTION)
      tree.Main.Glory.root.visible, tree.Main.NowRank.root.visible = false, false
    end)
    install.stage_field(window, "RefreshRankItem", function(index, item)
      render(index, item)
      if not context then return end
      local info = ArenaData.Rank.rankList[index + 1].info
      local row = item:GetChild("RankTips")
      local head = row:GetChild("Head")
      row:GetChild("RankTxt").visible = false
      local glory = row:GetChild("GloryList")
      if glory then glory.visible = false end
      local owner, panel = context, panels.ArenaRankWindow
      UIUtil.ShowPlayerHead(info, head, function()
        if owner ~= context or panel ~= panels.ArenaRankWindow then return end
        ActorService.GetOtherDetailInfoReq(info.uin, function(data)
          if owner == context and panel == panels.ArenaRankWindow then
            OpenWindow(WinResConfig.PlayerWindow.name, nil, data)
          end
        end)
      end)
    end)
  end

  function installers.PlayerWindow(window, install)
    local update = window.UpdateAccount
    install.stage_field(window, "UpdateAccount", function(...)
      update(...)
      local data = cell(update, "playerInfo")
      if not context or not data.info or not arena.npc_rank(data.info.uin) then return end
      local tree = cell(update, "uis")
      local left, right = tree.Main.Left, tree.Main.Right
      left.Time.root.visible, left.Guild.root.visible = false, false
      right.Plot.root.visible = false
      right.Title1.WordTxt.text = DESCRIPTION
      right.Title2.root.visible = false
      right.OtherMaterial.root.visible = false
      local battle = right.root:GetChild("BattleBtn")
      if battle then battle.visible = false end
    end)
  end

  function installers.ArenaRecordWindow(window, install)
    trackPanel("ArenaRecordWindow", window, install)
    local labels = window.UpdateTextDisplay
    install.stage_field(window, "UpdateTextDisplay", function(...)
      if not context then return labels(...) end
      ArenaMgr.UpdateText(cell(labels, "uis").Main.Title, "本地对练战绩", "Practice Records", LABEL)
    end)
  end

  function installers.FormationCardTipsWindow(window, install)
    trackPanel("FormationCardTipsWindow", window, install)
  end

  function installers.ArenaRewardWindow(window, install)
    local state, labels, time, initRedDot = window.GetState, window.UpdateTextDisplay, window.ShowTime, window.InitRedDot
    install.stage_field(window, "GetState", function(...)
      if context then return 0 end
      return state(...)
    end)
    install.stage_field(window, "UpdateTextDisplay", function(...)
      labels(...)
      if context then
        ArenaMgr.UpdateText(cell(labels, "uis").Main.Title, "原竞技奖励", "Arena Rewards", "原奖励规则待核对 · 仅查看")
      end
    end)
    install.stage_field(window, "ShowTime", function(...)
      if context then
        local tree = cell(time, "uis")
        tree.Main.Time.RankTxt.visible = false
        tree.Main.Time.TimeTxt.text = DEFERRED
      else
        return time(...)
      end
    end)
    install.stage_field(window, "InitRedDot", function(...)
      if not context then return initRedDot(...) end
    end)
  end

  function installers.BattleFinishWindow(window, install)
    local result = window.UpdateResult
    install.stage_field(window, "UpdateResult", function(...)
      result(...)
      local summary = cell(result, "challengeResult")
      local init = summary.battleData and summary.battleData.initData
      if summary.sceneType == 5 and init and arena.npc_rank(init.enemyUin) then
        cell(result, "uis").Main.TitleWord.NameTxt.text = "本地 NPC 对练"
      end
    end)
  end

  function ui.install(name, window)
    local prepare = installers[name]
    if not prepare or type(window) ~= "table" or installed[window] then return end
    local install = hooks.installation("本地竞技 " .. name)
    prepare(window, install)
    install.apply()
    installed[window] = true
  end

  return ui
end

return ArenaUI
