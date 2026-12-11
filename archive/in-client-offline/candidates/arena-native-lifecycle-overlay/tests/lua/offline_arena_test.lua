return function(root, case, directory, modules, flush, eq)
  local source = root .. "/outputs/game-source-134405/"
  package.path = source .. "?.lua;" .. package.path
  local function noop() end
  local hostCS, hostPrint = CS, print
  CS = nil
  dofile(source .. "Util.lua")
  CS, print = hostCS, hostPrint
  PrintTable, printWarning, printError = noop, noop, noop
  package.loaded.ErrorCode = {DealError = noop}
  package.loaded.Proto = dofile(source .. "Proto.lua")
  package.loaded.pb = {load = function() return true end}
  local binary, schema = dofile(root .. "/tests/lua/music_host_pb.lua")(dofile(source .. "Protoc.lua"))
  package.loaded.pb, package.loaded.Protoc = binary, schema
  package.preload.MsgWaiter = nil
  for name in pairs(package.preload) do
    if name:match("^Offline") and name ~= "OfflineMail" then package.preload[name] = nil end
  end
  CS.LuaSocketManager = {Singleton = {InitLua = noop, Send = function() error("offline transport used a socket") end}}
  local disk = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(directory)
  CS.System = {IO = disk}
  Application = CS.UnityEngine.Application
  COMMON_ITEM_ID = {ENERGY = 21000004}
  local assetReads, clockOffset, update = 0, 0
  CS.UnityEngine.Time = setmetatable({}, {__index = function() return os.clock() + clockOffset end})
  Time = CS.UnityEngine.Time
  CS.LuaUpdateManager = {Singleton = {InitLua = function(_, handler) update = handler end}}
  UpdateManager = require("UpdateManager")
  local realOpen, slot = io.open, "default"
  io.open = function(path, mode)
    local module = path:match("^/mem/StarfallOffline/arena%-assets/134405862109014364/([%w_]+%.lua)$")
    if module then
      assetReads = assetReads + 1
      return modules and realOpen(modules .. "/" .. module, mode)
    end
    if path == "/mem/StarfallOffline/profile-slot.txt" and mode == "rb" then
      return {read = function() return slot end, close = noop}
    end
    if path == "/mem/offline_trace.txt" then return realOpen(directory .. "/trace.txt", mode) end
    return realOpen(path, mode)
  end
  Json, TableData = require("Json"), require("TableData")
  Net = dofile(source .. "Net.lua")
  package.loaded.Net = Net
  dofile(source .. "ActorData.lua")
  local playerUin, firstUid = 9007199254741001, 90071992547410011
  ActorData.GetUin, ActorData.GetLevel, ActorData.GetExp = function() return playerUin end, function() return 1 end,
    function() return 0 end
  Language = {wordConfigName = "BaseWord_cn"}
  LoginData.serverTime = 1796690000
  WindowMsgEnum.Adventure = {REFRESH_MAP = 1}
  WindowMsgEnum.Arena = {GET_MATCH = 2}
  UILayer = {NetCheck = 1}
  WinResConfig = {NetCheckWindow = {name = "NetCheck"}, AdventureWindow = {name = "AdventureWindow"},
    ArenaWindow = {name = "ArenaWindow"}, FormationWindow = {name = "FormationWindow"},
    ArenaRecordWindow = {name = "ArenaRecordWindow"}, BattleAxisWindow = {name = "BattleAxisWindow"},
    BattleDataWindow = {name = "BattleDataWindow"}}
  local visible, opened, bridges = {}, {}, {}
  local recordWindow
  function OpenWindow(name, _, params)
    local bridge = {argTable = {params}, SetViewAsync = noop, SetView = noop}
    visible[name], opened[name], bridges[name] = true, params or true, bridge
    if name == "ArenaRecordWindow" and recordWindow then recordWindow.OnInit(bridge) end
    return true
  end
  function UIMgr:IsWindowOpen(name) return visible[name] == true end
  function UIMgr:IsWindowHide() return false end
  function UIMgr:GetWindow(name) return bridges[name] end
  function UIMgr:GetTopWindow() return visible.FormationWindow and "FormationWindow" or "ArenaWindow" end
  function UIMgr:HideWindow(name) visible[name] = nil end
  UIMgr.SendWindowMessage = noop
  UIUtil.GetResUrl = function(name) return name end
  RedDotMgr.UpdateNode = noop
  Assets = {GetFullVersion = function() return "2.0.0" end}
  BattleData = {ClearCachedChallengeStageRsp = noop}
  local playback, playbackCount = false, 0
  BattleMgr = {InitBattle = function(data, _, replay)
    playback, playbackCount = replay, playbackCount + 1
    opened.battle = data
  end}
  LoginMgr.ReturnToLogin = noop
  require("MsgWaiter")
  dofile(source .. "ArenaData.lua")
  dofile(source .. "ArenaMgr.lua")
  dofile(source .. "ArenaService.lua")
  dofile(source .. "FormationData.lua")
  dofile(source .. "FormationMgr.lua")
  dofile(source .. "FormationService.lua")
  dofile(source .. "BattleService.lua")

  local function locateCell(fn, name)
    for i = 1, math.huge do
      local key, value = debug.getupvalue(fn, i)
      assert(key, name)
      if key == name then return i, value end
    end
  end
  local function arenaUI(bootstrap)
    local _, result = locateCell(bootstrap.installArenaUI, "arenaUI")
    return result
  end
  local offline = require("OfflineBootstrap")
  local store, waiter, ui = offline.store, require("MsgWaiter"), arenaUI(offline)
  local currentHall
  local function enterMode()
    currentHall = dofile(source .. "ArenaWindow.lua")
    recordWindow = dofile(source .. "ArenaRecordWindow.lua")
    offline.installArenaUI("ArenaWindow", currentHall)
    offline.installArenaUI("ArenaRecordWindow", recordWindow)
    OpenWindow("ArenaWindow")
    currentHall.OnInit(bridges.ArenaWindow)
    return currentHall
  end
  local function finish()
    for _ = 1, 8 do flush() end
  end
  local function savedRecords()
    local data = store.load().localArena or {}
    return data.records or {}, data.recordOrder or {}
  end
  local function battleRecord(uid)
    local record
    BattleService.GetBattleRecordReq(uid, function(msg)
      ArenaData.CacheBattleRecord(msg)
      record = ArenaData.GetBattleRecord(uid)
    end)
    finish()
    return record
  end
  local function selectOpponent(rank)
    currentHall.StartBattle(ArenaData.Info.matchInfo.opponents[rank])
    finish()
    assert(type(opened.FormationWindow) == "table", "original 10112 and 1902 must open the practice formation")
    eq(opened.FormationWindow.enemyFormation.mapId, 50301101, "frozen template map")
    eq(FormationData.GetStagePrepareInfo(5, rank).uid, 5, "isolated original attack slot")
  end
  local function setCell(fn, name, value) debug.setupvalue(fn, locateCell(fn, name), value) end

  local function putTeam(level)
    local current = store.load()
    current.actor.uin = playerUin
    current.cardList = {}
    current.arenaInfo = {fightNum = 5, buyNum = 0, highRank = 196, historyHighRank = 190, rewardList = {1},
      matchInfo = {rank = 180, opponents = {}}}
    local template = TableData.GetConfig(50300101, "BaseArenaLevel")
    local cardPos, order = {}, {}
    for index, id in ipairs(template.card_list) do
      local card, uid = TableData.GetConfig(id, "BaseCard"), firstUid + index - 1
      local pos = template.card_site[index]
      cardPos[uid] = (18 - pos // 100) * 100 + pos % 100
      order[#order + 1] = {job = card.type, cardList = {uid}}
      current.cardList[index] = {cardId = id, cardUid = uid, uin = playerUin, level = level, quality = 0,
        grade = 0, fashionId = card.fashion_id, skill2Level = {}}
    end
    store.save(current)
    ActorData.GetCardList = function() return current.cardList end
    return cardPos, order
  end

  local function prepareClick(cardPos, order, buildPos)
    local window = dofile(source .. "FormationWindow.lua")
    local rawClick = window.ClickBattle
    window.InitLocalData()
    setCell(rawClick, "sceneType", 5)
    setCell(rawClick, "formationParam", opened.FormationWindow)
    setCell(rawClick, "curCard2Pos", cardPos)
    setCell(rawClick, "curBurstOrderSetting", order)
    setCell(rawClick, "curCaptainCardId", 10000101)
    setCell(rawClick, "curBuild2Pos", buildPos or {})
    window.GetEmbattledCardCount = function() return #ActorData.GetCardList() end
    window.GetEmbattledCardMaxCount = function() return 4 end
    offline.installArenaUI("FormationWindow", window)
    window.OnInit(bridges.FormationWindow)
    local confirmed
    MessageBox = {Show = function(text, yes)
      assert(text:find("本地 NPC 对练", 1, true), "the original battle button asks for local practice confirmation")
      confirmed = yes.touchCallback
    end}
    local before = store.revision()
    window.ClickBattle()
    assert(confirmed and before == store.revision(), "view click alone cannot reserve or advance a battle")
    confirmed()
    return window
  end

  local function integrateRecord(uid, record)
    local function node()
      return setmetatable({onClick = {Set = function(self, fn) self.call = fn end}}, {
        __index = {GetChild = function(self, name)
          local child = rawget(self, name) or node()
          self[name] = child
          return child
        end},
      })
    end
    UIUtil.SetText, UIUtil.SetBtnText, UIUtil.ShowPlayerHead = noop, noop, noop
    ChangeUIController = noop
    local list = dofile(source .. "ArenaRecordWindow.lua")
    local item = node()
    list.RefreshRecordItem(0, item)
    local row = item:GetChild("RecordTips")
    row:GetChild("DataBtn").onClick.call()
    eq(opened.BattleDataWindow[1].data, record.data, "original data button reads the exact record")
    row:GetChild("TimeAxisBtn").onClick.call()
    eq(opened.BattleAxisWindow[1].battleUid, uid, "original time axis uses same record UID")
    row:GetChild("PlayBackBtn").onClick.call()
    eq(playback, true, "original record playback flag")
    eq(opened.battle.initData.seqId, record.battleSeqId, "original replay uses saved, not current, battle")
  end

  if case == "native-lifecycle" then
    local windows, active, hidden, history, registered = {}, {}, {}, {}, {}
    local top, cleanups = nil, {}
    local function widget()
      return setmetatable({}, {__index = function(self, key)
        if key == "Set" or key == "Add" then return function(button, callback) button.callback = callback end end
        if key == "Call" then return function(button) if rawget(button, "callback") then button.callback() end end end
        if key == "GetChild" then return function(parent, name) return parent[name] end end
        local child = widget()
        self[key] = child
        return child
      end})
    end
    local function close(name)
      local bridge = active[name]
      assert(bridge, "closing an unopened original window: " .. name)
      active[name], hidden[name] = nil, nil
      cleanups[name] = (cleanups[name] or 0) + 1
      windows[name].OnClose()
    end
    UIMgr = {SendWindowMessage = noop}
    CS.UIManager, CS.UILayer = {Singleton = UIMgr}, {HUD = 1, NetCheck = 2}
    dofile(source .. "UIHelper.lua")
    function UIMgr:IsWindowOpen(name) return active[name] ~= nil and not hidden[name] end
    function UIMgr:IsWindowHide(name) return hidden[name] == true end
    function UIMgr:IsWindowInList(name) return history[name] == true end
    function UIMgr:GetWindow(name) return active[name] end
    function UIMgr:GetTopWindow() return top end
    function UIMgr:HideWindow(name) if active[name] then hidden[name] = true end end
    function UIMgr:RegisterLuaWindowType(name, _, below) registered[name] = below end
    UIMgr.SetNeedLoadPackage = noop
    function UIMgr:OpenWindow(name, layer, _, args)
      if layer == UILayer.NetCheck then active[name], hidden[name] = {}, nil return end
      local below, previous = registered[name], top
      assert(below ~= nil, "UIHelper must register the frozen window before opening it")
      local bridge = {argTable = args}
      local component = {Center = noop}
      function bridge:SetView(_, _, ready) ready(component) end
      function bridge:SetViewAsync(_, _, ready) self.ready = function() ready(component) end end
      active[name], history[name], top = bridge, true, name
      local window = assert(windows[name], name)
      window.OnInit(bridge)
      if previous and below == "close" then
        close(previous)
      elseif previous and (below == "" or below == "hide") then
        self:HideWindow(previous)
      end
      if bridge.ready then bridge.ready() end
    end
    function UIMgr:CloseWindow(name)
      close(name)
      if top == name then
        top = nil
        for _, parent in ipairs({"FormationWindow", "ArenaRankWindow", "ArenaWindow"}) do
          if hidden[parent] then top, hidden[parent] = parent, nil break end
        end
      end
    end
    ResourceManager, SoundUtil = {DestroyGameObject = noop}, {PlayMusic = noop, GetCurMusic = noop}
    RedDotMgr.RemoveNode, GuideMgr.SaveStageID = noop, noop
    DragDropManager = {inst = {dragAgent = {onDragEnd = {Remove = noop}, onDragMove = {Remove = noop}}}}
    InfoTipsUtil = dofile(source .. "InfoTipsUtil.lua")
    CurrencyReturnWindow = {SetCurrencyReturn = noop}
    FEATURE_ENUM = {ARENA_WINDOWS = 1, HOME_PLAYER_INFO = 2}
    RedDotArena = {ShowHome = function() return false end}
    ChangeUIController = noop
    UIUtil.GetBackgroundUrl, UIUtil.SetText, UIUtil.SetBtnText, UIUtil.SetCardShowSpineAutoAlpha = noop, noop, noop, noop
    UIUtil.GetFormatCount = noop
    TimeUtil = {FormatDate = noop}
    local function install(name, configure)
      local window = dofile(source .. name .. ".lua")
      configure(window)
      windows[name] = window
      offline.installArenaUI(name, window)
      return window
    end
    local hallTree
    local hall = install("ArenaWindow", function(window)
      local originalInit = window.OnInit
      window.UpdateTextDisplay = noop
      window.LoadBgTexture = function() setCell(originalInit, "bgPrefab", {}) end
      window.GetBuyNum = function() return 0 end
      GetArena_ArenaWindowUis = function() hallTree = widget(); return hallTree end
    end)
    hall.Init = noop
    local originalClick
    local formation = install("FormationWindow", function(window)
      originalClick = window.ClickBattle
      for _, name in ipairs({"Init", "InitBtn", "InitText", "InitScreenTips", "UpdateMap", "UpdateMapBuffList",
        "UpdateBurst", "UpdateInfo", "UpdateCardQuickOperation", "InitRedDot", "Destroy"}) do window[name] = noop end
      window.GetEmbattledCardCount, window.GetEmbattledCardMaxCount = function() return 4 end, function() return 4 end
      GetFormation_FormationWindowUis = function() return {Main = {c1Ctr = {}}} end
    end)
    local detail, renders = nil, 0
    install("FormationCardTipsWindow", function(window)
      window.InitBtn = noop
      local original = window.UpdateInfo
      window.UpdateInfo = function()
        local _, rendered = locateCell(original, "cardInfo")
        detail, renders = rendered, renders + 1
      end
      GetFormation_CardTipsWindowUis = function() return {} end
    end)
    local rank = install("ArenaRankWindow", function(window)
      window.InitBtn, window.Init = noop, noop
      GetArena_RankWindowUis = widget
    end)
    local playerTree
    install("PlayerWindow", function(window)
      window.InitBtn, window.UpdatePlayerInformation, window.UpdateGuildInfo = noop, noop, noop
      window.UpdateCardList, window.UpdateResourceState = noop, noop
      GetPlayerInfo_PlayerWindowUis = function() playerTree = widget(); return playerTree end
    end)
    local rewardTree
    local reward = install("ArenaRewardWindow", function(window)
      window.InitBtn, window.Init = noop, noop
      GetArena_RewardWindowUis = function() rewardTree = widget(); return rewardTree end
    end)
    install("ArenaRecordWindow", function(window)
      window.InitBtn, window.Init = noop, noop
      GetArena_RecordWindowUis = widget
    end)
    windows.HomeWindow = {OnInit = noop, OnClose = noop}
    local cardPos, order = putTeam(40)
    OpenWindow("ArenaWindow")
    finish()
    local owner = assert(ui.scope())
    hall.StartBattle(ArenaData.Info.matchInfo.opponents[1])
    finish()
    local form = assert(active.FormationWindow, "original 10112 and 1902 open Formation")
    eq(registered.FormationWindow, "close", "the original Formation closes its predecessor")
    eq(cleanups.ArenaWindow, 1, "the old Hall's original cleanup ran")
    assert(not active.ArenaWindow and history.ArenaWindow, "a closed Hall retains only a native navigation entry")
    local params = form.argTable[1]
    local card = SimpleCopy(params.enemyFormation.cardList[1])
    card.uin = params.opponentUin
    InfoTipsUtil.ShowCardTipsWindow(card, nil, nil, params.sceneType)
    finish()
    assert(detail, "native 1414 did not render after original Hall close: " .. tostring(FloatTipsUtil.lastText))
    eq(detail.level, card.level, "native 1414 renders the frozen NPC")
    eq(detail.fashionId, card.fashionId, "native 1414 shares original fashion")
    eq(ui.scope(), owner, "the original Hall close transfers its flow to Formation")
    assert(hidden.FormationWindow and active.FormationWindow == form, "the popup hides the original Formation bridge")
    UIMgr:CloseWindow("FormationCardTipsWindow")
    assert(UIMgr:IsWindowOpen("FormationWindow") and active.FormationWindow == form, "the popup restores the same Formation")

    local invalidCard = SimpleCopy(card)
    invalidCard.uid = invalidCard.uid + 10
    InfoTipsUtil.ShowCardTipsWindow(invalidCard, nil, nil, params.sceneType)
    finish()
    assert(not active.FormationCardTipsWindow and active.FormationWindow == form,
      "a bad native NPC card closes only its blank popup and restores Formation")
    eq(renders, 1, "a bad card never renders an empty success")
    local oldSequence = Net.msgSequence
    InfoTipsUtil.ShowCardTipsWindow(card, nil, nil, params.sceneType)
    UIMgr:CloseWindow("FormationCardTipsWindow")
    InfoTipsUtil.ShowCardTipsWindow(card, nil, nil, params.sceneType)
    local laterPopup = active.FormationCardTipsWindow
    Net.Send("GetOtherCardInfoReq", {cardUid = card.uid, targetUin = card.uin}, nil, nil, oldSequence, true)
    finish()
    eq(active.FormationCardTipsWindow, laterPopup, "old popup response and resend cannot close the new same-card popup")
    eq(renders, 2, "only the new popup consumes its success")
    UIMgr:CloseWindow("FormationCardTipsWindow")
    OpenWindow("ArenaWindow")
    finish()
    local reopened = assert(ui.scope(), "the old Formation close cannot clear the new Hall")
    assert(reopened ~= owner and not reopened.choice and not reopened.confirmation, "return to Hall acquires a fresh flow")
    eq(cleanups.FormationWindow, 1, "the old Formation's original cleanup ran")

    hallTree.Main.DefenseBtn.onClick:Call()
    finish()
    assert(active.FormationWindow.argTable[1].arenaDefense, "original 10117 opens the defense Formation")
    eq(ui.scope(), reopened, "defense inherits its authenticated Hall flow")
    OpenWindow("ArenaWindow")
    finish()
    local rankOwner = ui.scope()
    hallTree.Main.RankBtn.onClick:Call()
    finish()
    eq(ui.scope(), rankOwner, "original rank response owns the close transition")
    assert(active.ArenaRankWindow and not active.ArenaWindow, "local NPC list closes the previous Hall")
    local clickHead
    UIUtil.ShowPlayerHead = function(_, _, click) if click then clickHead = click end end
    rank.RefreshRankItem(0, widget())
    clickHead()
    finish()
    local player = assert(active.PlayerWindow, "original rank avatar opens the native player window")
    eq(player.argTable[1].info.uin, card.uin, "1113 keeps the exact NPC identity")
    eq(player.argTable[1].displayCards[1].cardUid, card.uid, "1113 uses the same card projection")
    eq(playerTree.Main.Left.Time.root.visible, false, "NPC profile hides original registration data")
    assert(hidden.ArenaRankWindow, "player details hide the parent list")
    UIMgr:CloseWindow("PlayerWindow")
    UIMgr:CloseWindow("ArenaRankWindow")
    assert(not ui.scope(), "closing the owned list without an arena successor leaves practice")

    OpenWindow("ArenaWindow")
    finish()
    local rewardOwner = ui.scope()
    local revision = store.revision()
    hallTree.Main.RewardBtn.onClick:Call()
    eq(ui.scope(), rewardOwner, "original reward button transfers its close transition")
    assert(active.ArenaRewardWindow and not active.ArenaWindow, "original reward preview closes Hall")
    eq(reward.GetState(0, 0), 0, "preview does not fabricate eligibility")
    assert(rewardTree.Main.Title.WordTxt.text:find("仅查看", 1, true), "original reward is marked read-only")
    eq(store.revision(), revision, "reward preview does not write")
    UIMgr:CloseWindow("ArenaRewardWindow")

    OpenWindow("ArenaWindow")
    finish()
    hall.StartBattle(ArenaData.Info.matchInfo.opponents[1])
    finish()
    params = active.FormationWindow.argTable[1]
    setCell(originalClick, "curCard2Pos", cardPos)
    setCell(originalClick, "curBurstOrderSetting", order)
    setCell(originalClick, "curCaptainCardId", 10000101)
    local confirmed
    MessageBox = {Show = function(_, yes) confirmed = yes.touchCallback end}
    formation.ClickBattle()
    confirmed()
    finish()
    eq(#waiter.waitMsgTable, 1, "native 1901 creates the original 1503 waiter before solving")
    eq(assetReads, 0, "native 1503 waits for an update")
    UIMgr:HideWindow("FormationWindow")
    top = WinResConfig.NetCheckWindow.name
    update()
    assert(assetReads > 0, "the original waiting layer cannot cancel the owned 1503")
    eq(playbackCount, 0, "the first update has no final playback")
    top, hidden.FormationWindow = "FormationWindow", nil
    for _ = 1, 250 do update() end
    finish()
    eq(playbackCount, 1, "native lifecycle reaches one original first-play listener")
    eq(#waiter.waitMsgTable, 0, "native first-play resolves its wait entry")
    OpenWindow("ArenaWindow")
    finish()
    local recordOwner = ui.scope()
    hallTree.Main.RecordBtn.onClick:Call()
    finish()
    eq(ui.scope(), recordOwner, "original record response transfers its close transition")
    assert(active.ArenaRecordWindow and not active.ArenaWindow, "local history closes the previous Hall")
    local uid = assert(ArenaData.records[1].battleUid)
    assert(battleRecord(uid), "1905 reads the actual completed record from the owned list")
    OpenWindow("HomeWindow")
    assert(not ui.scope(), "an actual unrelated close abandons the flow")
    eq(#waiter.waitMsgTable, 0, "leaving history keeps no waiters")
    eq(#store.load().localArena.recordOrder, 1, "leaving does not delete the original record")

    OpenWindow("ArenaWindow")
    finish()
    hall.StartBattle(ArenaData.Info.matchInfo.opponents[2])
    finish()
    setCell(originalClick, "curCard2Pos", cardPos)
    setCell(originalClick, "curBurstOrderSetting", order)
    setCell(originalClick, "curCaptainCardId", 10000101)
    formation.ClickBattle()
    confirmed()
    finish()
    eq(#waiter.waitMsgTable, 1, "second battle has a real native challenge waiter to cancel")
    OpenWindow("HomeWindow")
    finish()
    assert(not ui.scope(), "Home closes the owned original Formation")
    eq(#waiter.waitMsgTable, 0, "the real close clears its pending challenge waiter")
    eq(playbackCount, 1, "leaving before a second battle cannot reenter original playback")
    eq(#store.load().localArena.recordOrder, 1, "cancellation keeps the prior completed record")

    OpenWindow("ArenaWindow")
    finish()
    OpenWindow("FormationWindow", nil, {sceneType = ProtoEnum.SCENE_TYPE.MAIN_LINE})
    assert(active.FormationWindow and not ui.scope(), "a same-name PVE Formation cannot inherit the Hall flow")
    eq(#waiter.waitMsgTable, 0, "ordinary PVE entry remains independent")
    print("OFFLINE_ARENA_NATIVE-LIFECYCLE_OK")
    return
  end

  if case == "stale-view" then
    local hall = dofile(source .. "ArenaWindow.lua")
    hall.LoadBgTexture, hall.UpdateTextDisplay = noop, noop
    hall.GetBuyNum = function() return 0 end
    ResourceManager, SoundUtil = {DestroyGameObject = noop}, {PlayMusic = noop}
    RedDotMgr.RemoveNode = noop
    local sends, originalSend = 0, Net.Send
    Net.Send = function(name, ...)
      if name == "ArenaGetAllReq" then sends = sends + 1 end
      return originalSend(name, ...)
    end
    local renders = {}
    GetArena_ArenaWindowUis = function(com)
      renders[#renders + 1] = com.generation
      return {Main = {BattleInfo = {root = {}}}}
    end
    offline.installArenaUI("ArenaWindow", hall)
    local function queueView(name, window, args)
      local settings = WinResConfig[name] or {name = name}
      WinResConfig[name] = settings
      settings.package, settings.comName = "OriginalPackage", name
      visible[name] = true
      local pending, bridge = nil, {argTable = args}
      bridges[name] = bridge
      function bridge:SetViewAsync(packageName, component, ready)
        eq(self, bridge, "original native bridge receiver")
        eq(packageName, settings.package, "original package argument")
        eq(component, settings.comName, "original component argument")
        pending = ready
        return "original native return"
      end
      window.OnInit(bridge)
      assert(pending, "original window queues native view creation")
      return function(generation) pending({generation = generation, Center = noop}) end
    end

    local closed = queueView("ArenaWindow", hall)
    hall.OnClose()
    visible.ArenaWindow = nil
    bridges.ArenaWindow = nil
    closed("closed")
    eq(#renders, 0, "closed native callback must not write original hall uis")
    eq(sends, 0, "closed native callback must not start 10101")
    local old = queueView("ArenaWindow", hall)
    hall.OnClose()
    local current = queueView("ArenaWindow", hall)
    old("superseded before current")
    eq(#renders, 0, "older native callback cannot inherit reopened hall")
    current("current")
    finish()
    eq(sends, 1, "owned native callback starts the original 10101")
    eq(#ArenaData.Info.matchInfo.opponents, 3, "current hall completed the original request chain")
    hall.OnClose()
    local reverseOld = queueView("ArenaWindow", hall)
    hall.OnClose()
    local reverseCurrent = queueView("ArenaWindow", hall)
    reverseCurrent("current before superseded")
    reverseOld("superseded after current")
    eq(table.concat(renders, ","), "current,current before superseded", "reverse arrival cannot replace current hall uis")
    eq(sends, 2, "two current openings sent exactly two original requests")
    finish()

    local recordName, rankName, cardName = "ArenaRecordWindow", "ArenaRankWindow", "FormationCardTipsWindow"
    local history, rankWindow, cardWindow = dofile(source .. recordName .. ".lua"),
      dofile(source .. rankName .. ".lua"), dofile(source .. cardName .. ".lua")
    local function childTree(com)
      renders[#renders + 1] = com.generation
      local function section() return {root = {}, WordTxt = {}, TitleTxt = {}, SubtitleTxt = {}} end
      return {Main = {BackGround = {BackGroundLoader = {}}, Title = section(), Glory = section(), NowRank = section()}}
    end
    UIUtil.GetBackgroundUrl = noop
    FEATURE_ENUM = {ARENA_WINDOWS = 1}
    GetArena_RecordWindowUis, GetArena_RankWindowUis, GetFormation_CardTipsWindowUis = childTree, childTree, childTree
    history.InitBtn, history.Init, rankWindow.InitBtn, rankWindow.Init, cardWindow.InitBtn = noop, noop, noop, noop, noop
    local cardSeen
    local rawCardUpdate = cardWindow.UpdateInfo
    cardWindow.UpdateInfo = function()
      local _, data = locateCell(rawCardUpdate, "cardInfo")
      cardSeen = data
    end
    offline.installArenaUI(recordName, history)
    offline.installArenaUI(rankName, rankWindow)
    offline.installArenaUI(cardName, cardWindow)
    local historyOld = queueView(recordName, history)
    history.OnClose()
    local historyCurrent = queueView(recordName, history)
    local rankOld = queueView(rankName, rankWindow)
    rankWindow.OnClose()
    local rankCurrent = queueView(rankName, rankWindow)
    ArenaData.Rank = {rankList = {}}
    local card = {uin = 0, cardId = 10000101}
    local cardCurrent = queueView(cardName, cardWindow, {card})
    rankOld("old rank")
    cardCurrent("current card")
    eq(cardSeen, card, "original async card callback reads bridge argTable")
    rankCurrent("current rank")
    historyCurrent("current records")
    historyOld("old records")
    local abandoned = queueView(cardName, cardWindow, {card})
    hall.OnClose()
    visible.ArenaWindow, visible[cardName] = nil, nil
    bridges.ArenaWindow, bridges[cardName] = nil, nil
    abandoned("card after leaving hall")
    eq(#renders, 5, "only current callbacks for each tracked panel may render")
    eq(table.concat(renders, ",", 3), "current card,current rank,current records", "panel generations stay independent")
    print("OFFLINE_ARENA_STALE-VIEW_OK")
    return
  end

  if case == "cold" then
    enterMode()
    ArenaService.ArenaGetRecordReq()
    finish()
    local uid = assert(ArenaData.records[1].battleUid)
    local record = assert(battleRecord(uid), FloatTipsUtil.lastText)
    local file = assert(realOpen(directory .. "/expected.pb", "rb"))
    eq(record.data, file:read("a"), "record bytes survived a new process and profile reload")
    file:close()
    integrateRecord(uid, record)
    slot = "another-slot"
    ui.leave()
    offline = dofile(root .. "/patches/lua/OfflineBootstrap.lua")
    enterMode()
    assert(not battleRecord(uid), "an unrelated slot cannot read the local record")
    print("OFFLINE_ARENA_COLD_OK")
    return
  end
  if case == "pending-cold" then
    local current = store.load()
    local old = assert(current.localArena.pending)
    assert(old.originSession < current.transactionSession, "a new process has a successor transaction session")
    enterMode()
    ArenaService.ArenaGetAllReq()
    finish()
    selectOpponent(old.initData.stageId)
    BattleService.ChallengeStageReq({sceneType = 5, stageId = old.initData.stageId,
      seqId = old.preparedSeqId, win = false, battleData = {initData = old.initData}})
    ArenaService.ArenaGetRecordReq()
    finish()
    eq(#ArenaData.records, 0, "a reservation abandoned by the prior process is not a record")
    eq(#waiter.waitMsgTable, 0, "the new session frees a rejected old request")
    eq(assetReads, 0, "the new session cannot solve the old reservation")
    print("OFFLINE_ARENA_PENDING-COLD_OK")
    return
  end

  local cardPos, order = putTeam(case == "loss" and 1 or 40)
  ArenaService.ArenaGetAllReq()
  finish()
  eq(ArenaData.Info.fightNum, 5, "ordinary snapshot retained its archived count")
  enterMode()
  ArenaService.ArenaGetAllReq()
  finish()
  assert(ArenaData.Info, FloatTipsUtil.lastText or "original 10101 must deliver the local practice roster")
  eq(ArenaData.Info.fightNum, 0, "local practice has no fake quota")
  eq(#ArenaData.Info.matchInfo.opponents, 3, "the existing three candidate slots are populated")
  local rank = case == "loss" and 2 or 1
  selectOpponent(rank)
  if case == "out-of-order" then
    local window = currentHall
    local old, originalLoad = ArenaData.Info.matchInfo.opponents[1], ld
    local lateLoads = {}
    ld = function(name, callback)
      if name == "Formation" and callback then lateLoads[#lateLoads + 1] = callback
      else originalLoad(name, callback) end
    end
    window.StartBattle(old)
    finish()
    window.StartBattle(ArenaData.Info.matchInfo.opponents[3])
    finish()
    assert(#lateLoads == 2, "both original Formation callbacks are pending")
    lateLoads[2]()
    finish()
    local latest = assert(opened.FormationWindow)
    eq(latest.arenaRankId, 3, "the current rank-3 local choice opens first")
    lateLoads[1]()
    finish()
    eq(opened.FormationWindow, latest, "old async loading callback cannot take over the current view")
    eq(FormationMgr.cachedLastFormationParams, latest, "old async loading cannot change the native reopen parameters")
    print("OFFLINE_ARENA_OUT-OF-ORDER_OK")
    return
  end
  BattleService.SaveStagePrepareInfoReq(5, cardPos, {}, 10000101, order)
  finish()
  selectOpponent(rank)
  eq(FormationData.GetStagePrepareInfo(5, rank).cardUid2Pos[firstUid], cardPos[firstUid],
    "1906 round-trips the edited original positions")

  if case == "formation" then
    local extra = store.load()
    local buildingA, buildingB, buildingC = firstUid + 6, firstUid + 7, firstUid + 8
    for _, spec in ipairs({{buildingA, 21140001}, {buildingB, 21140003}, {buildingC, 21140003}}) do
      extra.items[#extra.items + 1] = {itemUid = spec[1], uin = playerUin, itemId = spec[2], count = 1}
    end
    store.save(extra)
    local before = store.revision()
    ArenaService.ArenaSetDefenseReq({cardUid2Pos = cardPos,
      buildUid2Pos = {[buildingA] = 101, [buildingB] = 103}, arenaMapId = 50301101,
      leaderCardId = 10000101, burstOrderSetting = order, formationType = 0})
    finish()
    eq(store.revision(), before + 1, "the original 10106 applies one valid save")
    eq(store.load().localArena.defense.cardUid2Pos[firstUid], 1203, "wire defense is mirrored once on send")
    ArenaService.ArenaGetAllDefenseReq(0)
    finish()
    eq(ArenaData.GetDefenseFormation().cardUid2Pos[firstUid], 603, "editor defense is mirrored once on delivery")
    eq(ArenaData.GetDefenseFormation().buildUid2Pos[buildingA], 101, "owned building also survives wire mirror")
    before = store.revision()
    Net.Send("ArenaSetDefenseReq", {defenseFormation = {formationType = 0, arenaMapId = 50301101,
      cardUid2Pos = {[firstUid] = 603}}})
    ArenaService.ArenaGetAllDefenseReq(1)
    for _, buildings in ipairs({
      {[buildingA] = 101, [buildingB] = 103, [buildingC] = 104},
      {[buildingA] = 800}, {[buildingC + 1] = 104}, {[buildingA] = 603},
    }) do
      ArenaService.ArenaSetDefenseReq({cardUid2Pos = cardPos, buildUid2Pos = buildings,
        arenaMapId = 50301101, leaderCardId = 10000101, burstOrderSetting = order, formationType = 0})
    end
    ArenaService.ArenaSetDefenseReq({cardUid2Pos = {}, buildUid2Pos = {}, arenaMapId = 50301101, formationType = 0})
    finish()
    eq(store.revision(), before, "invalid defense and existing friend route do not write practice")
    eq(store.load().localArena.attack.cardUid2Pos[firstUid], 603, "defense does not overwrite attack")
    print("OFFLINE_ARENA_FORMATION_OK")
    return
  end

  local prepareSequence, prepareMessage, challengeSequence, challengeMessage
  local originalSend = Net.Send
  Net.Send = function(name, message, callback, errorCallback, sequence, resend)
    if name == "PrepareBattleReq" then prepareSequence, prepareMessage = Net.msgSequence, SimpleCopy(message) end
    if name == "ChallengeStageReq" and not challengeSequence then
      challengeSequence, challengeMessage = Net.msgSequence, SimpleCopy(message)
    end
    return originalSend(name, message, callback, errorCallback, sequence, resend)
  end
  local originalDispatch = Net.LuaMsgDispatcher
  local committedRetry = case == "committed-hidden" or case == "committed-stale-session" or case == "committed-reopened"
  local leaveBeforePublish = case == "normal-hidden" or case == "write-recovered-reopened"
  local suppressDelivery = case == "response-lost" or committedRetry
  Net.LuaMsgDispatcher = function(id, bytes)
    if suppressDelivery and id == 101503 then return end
    return originalDispatch(id, bytes)
  end
  local before = store.revision()
  local buildPositions
  if case == "building" then
    local current = store.load()
    local uid = firstUid + 6
    current.items[#current.items + 1] = {itemUid = uid, itemId = 21140001, uin = playerUin, count = 1}
    store.save(current)
    before, buildPositions = store.revision(), {[uid] = 101}
  end
  local formationWindow = prepareClick(cardPos, order, buildPositions)
  eq(store.revision(), before + 1, "the 1901 reserves once")
  assert(prepareSequence and not challengeSequence, "original 1503 is emitted by the 1901 response listener")
  if case == "crash-after-prepare" then
    print("OFFLINE_ARENA_CRASH-AFTER-PREPARE_OK")
    return
  end
  originalSend("PrepareBattleReq", prepareMessage, nil, nil, prepareSequence, true)
  eq(store.revision(), before + 1, "a repeated 1901 cannot reserve a second sequence")
  finish()
  assert(challengeSequence and challengeMessage and #waiter.waitMsgTable == 1,
    "original 1503 wait entry must exist before solving")
  eq(assetReads, 0, "a 1503 registration performs no solver module reads")
  eq(challengeMessage.battleData.initData.actorLeft.uin, playerUin, "1901 preserves exact player int64")
  eq(#challengeMessage.battleData.initData.randomSeeds, 4096, "1901 retains the full original seed stream")
  local expectedSeq = challengeMessage.seqId
  eq(store.load().localArena.pending.preparedSeqId, expectedSeq, "1503 claims the stored 1901 reservation")
  local function assertNoResult()
    local _, records = savedRecords()
    eq(#records, 0, "abandoned battle has no record")
    eq(playbackCount, 0, "abandoned battle has no first playback")
    eq(#waiter.waitMsgTable, 0, "the original challenge waiter is freed")
  end
  if case == "cancel" or case == "stale" or case == "stale-input" or case == "deadline" then
    if case == "stale" or case == "stale-input" then
      local nextProfile = store.load()
      if case == "stale" then
        nextProfile.transactionSession = nextProfile.transactionSession + 1
      else
        nextProfile.localArena.pending.initData.randomSeeds[1] = -31
      end
      store.save(nextProfile)
    elseif case == "deadline" then
      clockOffset = 12
    else
      ui.leave_formation()
    end
    update()
    finish()
    assertNoResult()
    eq(assetReads, 0, "invalidated reservation must fail before loading original modules")
    print("OFFLINE_ARENA_" .. case:upper() .. "_OK")
    return
  end

  if case == "codec" then
    local encode = binary.encode
    binary.encode = function(name, data)
      if name == "BattleCompleteData" then error("codec failure injected") end
      return encode(name, data)
    end
  elseif case == "write-fail" or case == "write-after-copy" or case == "write-recovered-reopened" then
    local copy = disk.File.Copy
    disk.File.Copy = function(from, to)
      if from:match("profile%.json%.tmp$") then
        if case ~= "write-fail" then copy(from, to) end
        error("primary write failure injected")
      end
      return copy(from, to)
    end
  end
  local forged = SimpleCopy(challengeMessage)
  forged.battleData.initData.randomSeeds[1] = -77
  originalSend("ChallengeStageReq", forged, nil, nil, challengeSequence, true)
  finish()
  eq(#waiter.waitMsgTable, 1, "a mismatched same-sequence resend cannot cancel the true wait entry")
  originalSend("ChallengeStageReq", challengeMessage, nil, nil, challengeSequence, true)
  originalSend("ChallengeStageReq", challengeMessage)
  update()
  assert(assetReads > 0, "private solver starts from an update")
  eq(playbackCount, 0, "one update cannot play the committed result early")
  if case == "crash-during-solve" then
    print("OFFLINE_ARENA_CRASH-DURING-SOLVE_OK")
    return
  end
  for _ = 1, 250 do update() end
  if not leaveBeforePublish then finish() end
  if case == "codec" or case == "write-fail" then
    assertNoResult()
    assert(FloatTipsUtil.lastText:find("injected", 1, true), FloatTipsUtil.lastText)
    print("OFFLINE_ARENA_" .. case:upper() .. "_OK")
    return
  end
  if case == "write-after-copy" or case == "write-recovered-reopened" then
    CS.System.IO = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(directory)
  end
  if committedRetry or leaveBeforePublish then
    eq(playbackCount, 0, "committed battle has not reached the original first-play listener")
    local _, recorded = savedRecords()
    local uid = assert(recorded[1], "the dropped response has an immutable committed record")
    local revision, owner = store.revision(), ui.scope()
    local selection, confirmation = owner.choice, owner.confirmation
    local receive, releases = waiter.ReceiveMsg, {}
    waiter.ReceiveMsg = function(id, sequence, ret)
      if id == 101503 and ret == -1000 then releases[sequence] = (releases[sequence] or 0) + 1 end
      return receive(id, sequence, ret)
    end
    local newer = challengeSequence + 1
    if committedRetry then
      suppressDelivery = false
      originalSend("ChallengeStageReq", challengeMessage, nil, nil, challengeSequence, true)
      newer = Net.msgSequence
      originalSend("ChallengeStageReq", challengeMessage)
    end
    eq(#waiter.waitMsgTable, 2, "both original challenge sequences wait at final dispatch")
    local unrelated = Net.msgSequence + 100
    MsgWaiter("GetStagePrepareInfoRsp", "GetStagePrepareInfoReq", noop, unrelated)
    local savedProfile
    if case == "write-recovered-reopened" or case == "committed-reopened" then
      -- Reopening with different original params invalidates the opening even when no OnClose reached Lua.
      local replacement = SimpleCopy(opened.FormationWindow)
      replacement.arenaRankId = 3
      if case == "committed-reopened" then
        RedDotMgr.RemoveNode, GuideMgr.SaveStageID, formationWindow.ClearDrag = noop, noop, noop
        DragDropManager = {inst = {dragAgent = {onDragEnd = {Remove = noop}, onDragMove = {Remove = noop}}}}
        formationWindow.OnClose()
        assert(not ui.current(owner, selection, confirmation), "the original close invalidates its confirmation")
        eq(formationWindow.GetEmbattledCardCount(), 4, "host formation fixture can reopen")
        visible.FormationWindow = nil
        OpenWindow("FormationWindow", nil, replacement)
      end
      if case ~= "committed-reopened" then OpenWindow("FormationWindow", nil, replacement) end
      formationWindow.OnInit(bridges.FormationWindow)
    elseif case == "committed-stale-session" then
      savedProfile = store.load()
      local restarted = SimpleCopy(savedProfile)
      restarted.transactionSession = restarted.transactionSession + 1
      store.save(restarted)
      revision = store.revision()
    else
      visible.FormationWindow = nil
    end
    if case ~= "committed-reopened" then
      assert(ui.current(owner, selection, confirmation), "fixture leaves original context, choice and confirmation unchanged")
    end
    finish()
    eq(playbackCount, 0, "queued committed 101503 cannot reach the original listener after losing eligibility")
    eq(releases[challengeSequence], 1, "same sequence releases exactly its own waiter")
    eq(releases[newer], 1, "new sequence releases exactly its own waiter")
    eq(#waiter.waitMsgTable, 1, "only the unrelated waiter is retained")
    eq(waiter.waitMsgTable[1].sequence, unrelated, "invalid 101503 does not touch another RPC waiter")
    waiter.ReceiveMsg(101902, unrelated, -1000)
    if savedProfile then
      eq(store.revision(), revision, "a stale session dispatch leaves its saved history untouched")
      store.save(savedProfile)
      revision = store.revision()
    end
    enterMode()
    ArenaService.ArenaGetRecordReq()
    finish()
    eq(ArenaData.records[1].battleUid, uid, "hiding formation preserves the committed index")
    assert(battleRecord(uid), "committed result remains readable over 1905")
    eq(store.revision(), revision, "aborted playback and historical read do not change the committed revision")
    print("OFFLINE_ARENA_" .. case:upper() .. "_OK")
    return
  elseif case == "response-lost" then
    eq(playbackCount, 0, "host drops the first committed response")
    suppressDelivery = false
    originalSend("ChallengeStageReq", challengeMessage, nil, nil, challengeSequence, true)
    finish()
  end
  eq(playbackCount, 1, FloatTipsUtil.lastText or "one original first playback")
  eq(#waiter.waitMsgTable, 0, "success and duplicate 1503 waiters drained")
  local records, recorded = savedRecords()
  eq(#recorded, 1, "the arena job settles exactly once after retries")
  local uid = recorded[1]
  assert(math.type(uid) == "integer" and uid > 2^53 and uid ~= expectedSeq, "record ID is distinct exact int64")
  local result = assert(ArenaData.challengeStageRsp)
  eq(result.win, case ~= "loss", "win and loss are from the original calculation")
  assert(result.battleData.totalFrame > 0 and #result.battleData.unitDamage > 0
    and #result.battleData.unitRecords >= 8 and #result.battleData.skillInfos > 0,
    "first playback has the original statistics and skill timeline")
  eq(result.battleData.initData.actorLeft.unitList[4].uid, firstUid, "result preserves the exact physical unit UID")
  if case == "building" then
    eq(result.battleData.initData.actorLeft.unitList[5].id, 13400001, "original battle uses owned building config")
  end
  local committed = store.load()
  eq(committed.arenaInfo.fightNum, 5, "practice never consumes the archived count")
  eq(committed.arenaInfo.matchInfo.rank, 180, "practice never writes original rank")
  eq(committed.nextBattleSeqId, expectedSeq + 1, "only one prepare consumes the common sequence")
  eq(committed.processed_battles[tostring(expectedSeq)], nil, "practice does not touch the PVE result ledger")
  local stored = records[tostring(uid)]
  eq(stored.bytesEncoding, "hex", "record has a single ASCII encoded body")
  assert(stored.data == nil, "raw binary never enters the JSON save")
  local receipt = committed.processed_transactions["arena:default:" .. expectedSeq].result
  assert(receipt.battleUid == uid and receipt.storedData == nil and receipt.battleData == nil,
    "settlement receipt references the single payload")
  local revision = store.revision()
  originalSend("ChallengeStageReq", challengeMessage)
  finish()
  eq(playbackCount, 1, "a later 1503 retry cannot reopen the battle")
  eq(store.revision(), revision, "a later 1503 retry is read-only")

  ui.leave_formation()
  ArenaService.ArenaGetRecordReq()
  finish()
  eq(ArenaData.records[1].battleUid, uid, "original record list reads the committed index")
  local record = assert(battleRecord(uid), FloatTipsUtil.lastText)
  eq(record.data, binary.encode("BattleCompleteData", record.battleData), "1905 returns one original binary body")
  local f = assert(realOpen(directory .. "/expected.pb", "wb"))
  f:write(record.data)
  f:close()
  integrateRecord(uid, record)
  eq(store.revision(), revision, "history, time axis and replay cannot settle another battle")
  committed.cardList[1].level = 50
  store.save(committed)
  eq(battleRecord(uid).data, record.data, "record bytes survive current card growth")
  if case == "corrupt" then
    committed.localArena.records[tostring(uid)].storedData = "ç"
    store.save(committed)
    assert(not battleRecord(uid), "invalid ASCII record cannot be replayed")
    eq(#waiter.waitMsgTable, 0, "bad record releases its only waiter")
  elseif case == "mixed-records" then
    local original = store.load()
    local current = SimpleCopy(original)
    local historyOrder = current.localArena.recordOrder
    local missing = uid + 1
    historyOrder[#historyOrder + 1] = missing
    store.save(current)
    local revision = store.revision()
    -- Clear the original list so a refused 10103 cannot pass by reusing stale UI data.
    ArenaData.records = nil
    ArenaService.ArenaGetRecordReq()
    finish()
    assert(ArenaData.records, "one missing record conceals the valid original record in 10103")
    eq(#ArenaData.records, 1, "only the real record is listed")
    eq(ArenaData.records[1].battleUid, uid, "valid int64 UID survives another bad index")
    eq(battleRecord(uid).data, record.data, "the original record body remains readable")
    assert(not battleRecord(missing), "1905 rejects the missing record")
    eq(#waiter.waitMsgTable, 0, "bad record releases its own waiter")
    eq(store.revision(), revision, "mixed record reads leave the stored index and record unchanged")

    store.save(original)
    selectOpponent(1)
    prepareClick(cardPos, order)
    finish()
    for _ = 1, 250 do update() end
    finish()
    local both = store.load()
    local latest = both.localArena.recordOrder[2]
    assert(latest and latest ~= uid, "a second complete original battle produces its own record")
    local function checkList(expected)
      ArenaData.records = nil
      ArenaService.ArenaGetRecordReq()
      finish()
      assert(ArenaData.records, "partial record list must reach the original 10103 listener")
      eq(#ArenaData.records, #expected, "only expected valid records are listed")
      for index, expectedUid in ipairs(expected) do
        eq(ArenaData.records[index].battleUid, expectedUid, "valid physical index order and exact int64 UID")
      end
    end
    checkList({latest, uid})
    local disorder = SimpleCopy(both)
    disorder.localArena.recordOrder = {[1] = uid, [3] = latest, [4] = tostring(uid), [5] = true, invalid = false}
    store.save(disorder)
    checkList({latest, uid})

    local function malformedBody(row)
      local altered = SimpleCopy(record.battleData)
      altered.initData.enemyUin = altered.initData.enemyUin + 1
      local bytes = binary.encode("BattleCompleteData", altered)
      local hash = 2166136261
      for index = 1, #bytes do hash = ((hash ~ bytes:byte(index)) * 16777619) & 0xffffffff end
      row.byteLength, row.checksum = #bytes, hash
      row.storedData = bytes:gsub(".", function(c) return ("%02x"):format(c:byte()) end)
    end
    for _, corrupt in ipairs({
      function(row) row.slot = "another-slot" end,
      function(row) row.uin = row.uin + 1 end,
      function(row) row.opponent.uin = row.targetId + 1 end,
      function(row) row.storedData = "broken hex" end,
      malformedBody,
    }) do
      local damaged = SimpleCopy(both)
      corrupt(damaged.localArena.records[tostring(uid)])
      store.save(damaged)
      local disk = store.export_text()
      checkList({latest})
      assert(battleRecord(latest), "latest original battle remains accessible through 1905")
      assert(not battleRecord(uid), "1905 rejects the corrupt target with the same stored identity")
      eq(#waiter.waitMsgTable, 0, "10103 and 1905 clear their respective original waiters")
      eq(store.export_text(), disk, "listing and reading preserve both valid and malformed stored bytes")
    end

    local allDamaged = SimpleCopy(both)
    allDamaged.localArena.recordOrder = {missing + 10}
    store.save(allDamaged)
    ArenaData.records = nil
    ArenaService.ArenaGetRecordReq()
    finish()
    assert(not ArenaData.records and FloatTipsUtil.lastText:find("没有可读取的战报", 1, true),
      "a fully damaged index is distinguishable from true empty history")
    eq(#waiter.waitMsgTable, 0, "an all-damaged list refuses its own waiter")
    local trace = assert(realOpen(directory .. "/trace.txt", "rb"))
    local lines = trace:read("a")
    trace:close()
    for _, evidence in ipairs({tostring(missing), "战报索引位置缺失", "战报索引重复", "战报索引 ID 无效",
      "战报索引位置无效", "战报载荷损坏", "竞技战报和保存的索引不一致"}) do
      assert(lines:find(evidence, 1, true), "missing per-entry record diagnostic: " .. evidence)
    end
  end
  print("OFFLINE_ARENA_" .. case:upper() .. "_OK")
end
