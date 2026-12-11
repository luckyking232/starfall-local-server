return function(root, case, directory, eq, bytecode, mini1, market)
  local physicsBytecode = not mini1 and not market and bytecode
  local source = root .. "/outputs/game-source-134405/"
  package.path = source .. "?.lua;" .. package.path
  if bytecode then package.path = bytecode .. "/?.lua;" .. package.path end
  local function noop() end
  local function copy(value)
    if type(value) ~= "table" then return value end
    local copyValue = {}
    for key, child in pairs(value) do copyValue[key] = copy(child) end
    return copyValue
  end
  local function setUpvalue(fn, wanted, value)
    for i = 1, math.huge do
      local name = debug.getupvalue(fn, i)
      assert(name, wanted)
      if name == wanted then debug.setupvalue(fn, i, value) return end
    end
  end
  local function getUpvalue(fn, wanted)
    for i = 1, math.huge do
      local name, value = debug.getupvalue(fn, i)
      assert(name, wanted)
      if name == wanted then return value end
    end
  end

  -- The host substitutes native pb, FairyGUI, camera coordinates and contact detection.
  -- Lua protocol, dispatcher, waiter, original windows/controller, and profile logic are real.
  local bodies = {}
  local pb = {option = noop}
  function pb.encode(name, value)
    local data = copy(value)
    if name == "ActivityPlayMiniGameReq" then
      for key in pairs(data) do
        assert(key == "activityId" or key == "gameId" or key == "records" or key == "playSec" or key == "extStat",
          "private permit escaped into business payload")
      end
    end
    bodies[#bodies + 1] = {name = name, value = data}
    return tostring(#bodies)
  end
  function pb.decode(name, body)
    local entry = assert(bodies[tonumber(body)], name)
    eq(entry.name, name, "expected message type")
    return copy(entry.value)
  end
  local vectorMt = {}
  local function vector(x, y, z) return setmetatable({x = x or 0, y = y or 0, z = z or 0}, vectorMt) end
  vectorMt.__add = function(a, b) return vector(a.x + b.x, a.y + b.y, a.z + b.z) end
  vectorMt.__sub = function(a, b) return vector(a.x - b.x, a.y - b.y, a.z - b.z) end
  vectorMt.__mul = function(a, b) return vector(a.x * b, a.y * b, a.z * b) end
  Vector2 = setmetatable({zero = vector(), right = vector(1), up = vector(0, 1)},
    {__call = function(_, ...) return vector(...) end})
  Vector3 = setmetatable({zero = vector(), negativeInfinity = vector(-1e9, -1e9),
    positiveInfinity = vector(1e9, 1e9)}, {__call = function(_, ...) return vector(...) end})
  local function event()
    return {Set = function(self, fn) self.click = fn end, Add = function(self, fn) self.click = fn end,
      Call = function(self) self.click() end}
  end
  local function node()
    local methods = {}
    function methods:GetChild(name)
      if name:find("_EFFECT_HOLDER$") then return rawget(self, name) end
      if mini1 and name == "EffectHolder" then return rawget(self, name) end
      return self[name]
    end
    function methods:GetController(name) return self[name] end
    function methods:GetChildAt(index) return self.children[index + 1] end
    function methods:AddChild(child)
      self.children[#self.children + 1] = child
      self.numChildren = #self.children
      if child.name then self[child.name] = child end
    end
    function methods:AddItemFromPool()
      local item = node()
      self:AddChild(item)
      return item
    end
    function methods:RemoveChildrenToPool() self.children, self.numChildren = {}, 0 end
    function methods:SetXY(x, y)
      self.position = vector(x, y)
      self.displayObject.cachedTransform.position = vector(x, y)
    end
    function methods:SetNativeObject(object) self.displayObject.wrapTarget = object end
    methods.Center, methods.SetPivot, methods.SetChildIndex, methods.SetVirtual, methods.Dispose = noop, noop, noop, noop, noop
    methods.ResizeToFit = noop
    methods.TransformPoint = function(_, point) return point end
    methods.LocalToGlobal, methods.GlobalToLocal = methods.TransformPoint, methods.TransformPoint
    local transform = {position = vector(), localEulerAngles = vector(), IsNull = function() return false end}
    return setmetatable({numChildren = 0, children = {}, width = 400, height = 350, x = 0, y = 0,
      position = vector(), displayObject = {cachedTransform = transform, gameObject = {transform = transform}}}, {
      __index = function(self, key)
        local value = methods[key] or ((key == "onClick" or key == "onAction" or key == "onBegin" or key == "onEnd") and event() or node())
        self[key] = value
        return value
      end,
    })
  end

  local protoc = {load = function() return true end}
  if market then
    package.preload.pb, package.loaded.pb = nil, nil
    local binary, schema = dofile(root .. "/tests/lua/music_host_pb.lua")(dofile(source .. "Protoc.lua"))
    local encode, decode = pb.encode, pb.decode
    local wire = {Msg = true, ActivityStageShopBuyReq = true, ActivityStageShopBuyRsp = true}
    pb.encode = function(name, value) return (wire[name] and binary.encode or encode)(name, value) end
    pb.decode = function(name, value) return (wire[name] and binary.decode or decode)(name, value) end
    pb.option, protoc = binary.option, schema
  end
  package.loaded.pb, package.loaded.Protoc = pb, protoc
  package.loaded.ErrorCode = {DealError = noop}
  package.loaded.Proto = dofile(source .. "Proto.lua")
  package.preload.MsgWaiter = nil
  for name in pairs(package.preload) do
    if name:match("^Offline") and name ~= "OfflineMail" then package.preload[name] = nil end
  end
  local hostCS, hostPrint = CS, print
  CS = nil
  dofile(source .. "Util.lua")
  CS, print = hostCS, hostPrint
  Language = {wordConfigName = "BaseWord_cn"}
  Json, TableData = require("Json"), require("TableData")
  PrintTable, printWarning, printError = noop, noop, noop
  COMMON_ITEM_ID = {ENERGY = 21000004}
  SDKManager = {UseSDK = false}
  SETTING_TYPE_ENUM = {ACCOUNT = 0}
  SOUND_EVENT_ENUM = {TAB_TAG1 = "tab"}
  UILayer = {NetCheck = 1}
  RED_DOT_DATA_TYPE = {ACTIVITY_DUNGENON = "activity"}
  RedDotMgr.AddNode, RedDotMgr.UpdateNode = noop, noop
  RedDotActivityDungeon = {MiniGame2_DailyTaskRewardable = noop, MiniGame2_TaskRewardable = noop}
  WindowMsgEnum.Activity2_MiniGame = {REFRESH_MINIGAME_INFO = 1, RESET = 2}
  if market then
    WindowMsgEnum.ActivityDungeon = {REFRESH_SHOP = 93}
    WindowMsgEnum.Passport = {ACTIVATE = 94}
    ChangeController = function(ctrl, index) ctrl.selectedIndex = index end
    Mathf = {FloorToInt = math.floor}
    ShopMgr = {GetLookDetailsBtn = function() return nil, {} end}
    UIUtil.SetIconById, UIUtil.InitAssetsTips = noop, function(list, ids) list.assetIds = copy(ids) end
    UIUtil.GetResUrl = function(value) return value end
    USE_TYPE = {CARD = 1, BADGE = 2}
  end
  StageCamera = {main = {transform = {position = vector()}, ScreenToWorldPoint = function(_, p) return p end,
    WorldToScreenPoint = function(_, p) return p end}}
  Screen, Time, Stage, UIContentScaler = {height = 1000}, {deltaTime = 0.6}, {inst = {scaleX = 1}}, {scaleFactor = 1}
  RuntimePlatform, Const, Color = {WindowsEditor = -1, OSXEditor = -2}, {DefaultUIScale = 1}, {}
  Const.gridSpeed = 0
  UIUtil.SetText = function(target, text, child) (child and target:GetChild(child) or target).text = text end
  UIUtil.ShowItemFrame, UIUtil.SetObjectToUI, UIUtil.GetBackgroundUrl, UIUtil.SetBtnText = noop, noop, noop, noop
  PlayUITrans, ChangeUIController = noop, noop
  if market then ChangeUIController = function(control, name, index) control[name] = index end end
  SoundUtil = {PlayUISfx = noop}
  ResourceManager = {Instantiate = function() return {transform = {}} end}
  LuaUtil = {PlayEffectAtTime = noop, SetScale = noop}
  TimeUtil = {FormatOfflineTime = tostring, FormatEnTime = tostring}
  FairyGUI = {ObjectType = {}, UIObjectFactory = {NewObject = node}}
  LongPressGesture = {GetLongPressGesture = node}
  local confirm, cancel
  MessageBox = {Show = function(_, yes, no) confirm, cancel = yes.touchCallback, no.touchCallback end}
  SettingUtil.AccountCenter, SettingUtil.ChangeAccount, SettingUtil.CustomService = noop, noop, noop
  CS.LuaSocketManager = {Singleton = {InitLua = noop, Send = function() error("unexpected native socket") end}}
  CS.UnityEngine.Physics2D = {OverlapCircleAll = noop}
  CS.UnityEngine.Debug = {DrawLine = function() error("unexpected DrawLine") end}
  Application = CS.UnityEngine.Application
  local disk = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(directory)
  CS.System = {IO = disk}
  local now, hostTime = 1796690000, os.time
  os.time = function(date) return date and hostTime(date) or now end
  LoginData.serverTime = now
  LoadBaseConfig = nil
  local world
  if not physicsBytecode then
    package.loaded.PhysicsScriptList = true
    BodyType, MathConst = {Static = 1}, {Infinity = math.huge}
    local function body(x, y)
      return {x = x or 0, y = y or 0, angle = 0, init = noop, setMass = noop,
        setPos = function(self, nx, ny) self.x, self.y = nx, ny end}
    end
    Rectangle, Circle = {New = body}, {New = body}
    World = {}
    function World:step(dt, ...)
      self.steps[#self.steps + 1] = dt
      return ...
    end
    function World.New(contact)
      world = setmetatable({objects = {}, steps = {}, contact = contact}, {__index = World})
      function world:addBody(object) self.objects[#self.objects + 1] = object end
      function world:removeBody(object)
        for index, candidate in ipairs(self.objects) do
          if candidate == object then table.remove(self.objects, index) return end
        end
      end
      return world
    end
  end
  local updates = {}
  UpdateManager = {AddUpdateHandler = function(fn) updates[fn] = true end,
    RemoveUpdateHandler = function(fn) updates[fn] = nil end}
  local function tick()
    for fn in pairs(copy(updates)) do fn() end
  end

  local pending, replies, notices, prizes, broadcasts = {}, {}, {}, {}, 0
  LeanTween.delayedCall = function(_, fn) pending[#pending + 1] = fn end
  local function flush()
    while #pending > 0 do
      local old = pending
      pending = {}
      for _, fn in ipairs(old) do fn() end
    end
  end
  local function deliverOne()
    return assert(table.remove(pending, 1), "expected a queued delivery")()
  end
  FloatTipsUtil.ShowWarnTips = function(text) notices[#notices + 1] = text end
  function UIMgr:SendBroadcastMessage(msg) if msg == "item-change" then broadcasts = broadcasts + 1 end end
  GetItemTips = {Show = function(drops) prizes[#prizes + 1] = drops end}
  local panes, stack, lifecycle = {}, {}, {}
  local main, game, submit, tasks, records = "Activity2MiniGameMainWindow", "Activity2MiniGameWindow",
    "Activity2MiniGameSubmitWindow", "Activity2MiniGameTaskWindow", "Activity2MiniGameRecordWindow"
  WinResConfig = {NetCheckWindow = {name = "waiting"}, HomeWindow = {name = "home"}}
  for _, name in ipairs({main, game, submit, tasks, records, "ActorInfoWindow"}) do
    WinResConfig[name] = {name = name, package = "test", comName = name}
  end
  if market then
    for i = 1, 40 do
      local name = i == 1 and "ActivityShopWindow" or "Activity" .. i .. "ShopWindow"
      WinResConfig[name] = {name = name, package = "test", comName = name}
    end
    WinResConfig.Activity26PassportWindow = {name = "Activity26PassportWindow"}
    WinResConfig.ShopTokensTipsWindow = {name = "ShopTokensTipsWindow", package = "test", comName = "ShopTokensTipsWindow"}
  end
  function UIMgr:IsWindowOpen(name) return panes[name] ~= nil end
  function UIMgr:HideWindow(name) panes[name] = nil end
  function UIMgr:SendWindowMessage(name, message, ...)
    if panes[name] then require(name).HandleMessage(message, ...) end
  end
  function UIMgr:CloseWindow(name)
    if not panes[name] then return end
    panes[name] = nil
    for i = #stack, 1, -1 do if stack[i] == name then table.remove(stack, i) break end end
    require(name).OnClose()
  end
  function UIMgr:CloseToWindow(name)
    while #stack > 0 and stack[#stack] ~= name do self:CloseWindow(stack[#stack]) end
  end
  function OpenWindow(name, _, ...)
    if name == "waiting" then panes.waiting = true return true end
    if panes[name] then return false end
    local pane = node()
    panes[name] = pane
    stack[#stack + 1] = name
    local function setView(_, _, _, callback)
      local ready = function() callback(pane) end
      if not lifecycle.defer_ready or not lifecycle.defer_ready(name, ready) then ready() end
    end
    local originalBridge = {argTable = {...}, SetViewAsync = setView, SetView = setView}
    local init = function() require(name).OnInit(originalBridge) end
    if market and name == "ShopTokensTipsWindow" then
      local module = require(name)
      local bootstrap = package.loaded.OfflineBootstrap
      if bootstrap and bootstrap.installHistoricalMarketConfirmation then bootstrap.installHistoricalMarketConfirmation(module) end
    end
    if not lifecycle.defer_init or not lifecycle.defer_init(name, init, originalBridge) then init() end
    return true
  end
  dofile(source .. "LoadModule.lua")
  local crossListeners = 0
  local function bootNet()
    Net = dofile((market and bytecode .. "/" or source) .. "Net.lua")
    package.loaded.Net = Net
    local dispatch = Net.LuaMsgDispatcher
    Net.LuaMsgDispatcher = function(id, content)
      local envelope = pb.decode("Msg", content)
      replies[#replies + 1] = {head = envelope.head, body = pb.decode(Proto.MsgNameByID[id], envelope.body)}
      dispatch(id, content)
    end
    for _, req in ipairs({"ActivityGetMiniGame", "ActivityPlayMiniGame", "ActivityRewardMiniGame"}) do
      Net.AddListener(req .. "Rsp", function() crossListeners = crossListeners + 1 end)
    end
    package.loaded.ActivityDungeonScriptList, package.loaded.ActivityDungeonService = nil, nil
    ld("ActivityDungeon")
  end
  bootNet()
  local waiter = require("MsgWaiter")
  dofile(source .. "ActorData.lua")
  local otherTasks = {{taskId = 70460201, state = 0}}
  local currentActivity = {baseInfo = {activityId = 777}, taskList = otherTasks}
  ActivityDungeonData.SaveShowId(2)
  ActivityDungeonData.SetActivityInfo(currentActivity, 2)
  ActivityDungeonData.SaveActivityData({id = 777}, 2)
  if case == "isolation" then
    ld("Activity2_MiniGame")
    Activity2_MiniGameData.SetMiniGameInfo({gameId = 777})
  end

  local offline = require("OfflineBootstrap")
  local store = offline.store
  local seeded = store.load()
  seeded.items = {{itemUid = 1, itemId = 21000004, count = 5, uin = seeded.actor.uin, expireStamp = 0}}
  seeded.itemsDirty, seeded.nextItemUid = true, 9007199254740999
  seeded.energyState = {lastSettleStamp = now - 1000, nextRecoverStamp = now, recoverDoneStamp = 0}
  store.save(seeded)
  local profilePath = "/mem/StarfallOffline/default/profile.json"
  local function snapshot() return {disk.File.ReadAllText(profilePath), disk.File.ReadAllText(profilePath .. ".bak")} end
  local function unchanged(before, why)
    eq(disk.File.ReadAllText(profilePath), before[1], why .. " primary")
    eq(disk.File.ReadAllText(profilePath .. ".bak"), before[2], why .. " backup")
  end
  local latestRequest, latestSequence, lastClaim, lastClaimSeq, lastDaily, lastDailySeq
  local function intercept()
    local send = Net.Send
    Net.Send = function(name, msg, callback, err, sequence, resend)
      local nextSequence = sequence or Net.msgSequence
      if name == "ActivityPlayMiniGameReq" then latestRequest, latestSequence = msg, nextSequence end
      if name == "ActivityStageTaskRewardReq" then lastClaim, lastClaimSeq = msg, nextSequence end
      if name == "ActivityRewardMiniGameReq" then lastDaily, lastDailySeq = msg, nextSequence end
      return send(name, msg, callback, err, sequence, resend)
    end
  end
  intercept()
  local account = require("ActorInfoWindow")
  local settingsPane = node()
  setUpvalue(account.UpdateAccount, "uis", {Main = {GameSet = {SetUI = {SetTipsList = settingsPane}}}})
  if offline.installHistoricalMenu then offline.installHistoricalMenu(account) end
  account.UpdateAccount()
  if mini1 then
    return dofile(root .. "/tests/lua/offline_historical_mini1_test.lua")({
      case = case, eq = eq, noop = noop, copy = copy, node = node, getUpvalue = getUpvalue,
      panes = panes, lifecycle = lifecycle, settingsPane = settingsPane, account = account, tick = tick, flush = flush,
      notices = notices, replies = replies, prizes = prizes, store = store, disk = disk, pb = pb,
      seeded = seeded, waiter = waiter, currentActivity = currentActivity, bootNet = bootNet,
      snapshot = snapshot, unchanged = unchanged, source = source, profilePath = profilePath,
      clickDialog = function(yes) return (yes and confirm or cancel)() end,
      captured = function() return latestRequest, latestSequence, lastClaim, lastClaimSeq, lastDaily, lastDailySeq end,
      setNow = function(stamp) now = stamp end, intercept = intercept,
      crossListeners = function() return crossListeners end,
    })
  end
  eq(settingsPane.numChildren, 6, "original account settings appends the requested local-history rows")
  local row = settingsPane.children[4]
  eq(row.NameTxt.text, "本地历史模式", "history entry is explicitly labelled")
  local function enter() row.AdaptBtn.onClick:Call() flush() end
  local before = snapshot()
  if case == "install-retry" then
    local originalMain, originalGame, originalSubmit = require(main), require(game), require(submit)
    local savedMainInit = originalMain.OnInit
    local originalInfoReq = Activity2_MiniGameService.MiniGameInfoReq
    local savedServiceEnv = getUpvalue(originalInfoReq, "_ENV")
    local savedInit, savedStart = originalSubmit.InitBtn, getUpvalue(originalGame.UpdateInfo, "StartGame")
    local controller = require("Activity2_MiniGameController")
    local drop = controller.DropReadyFruit
    controller.DropReadyFruit = function() end
    enter()
    assert(not panes[main], "missing original world anchor must fail before history hooks are installed")
    assert(originalMain.OnInit == savedMainInit and getUpvalue(originalGame.UpdateInfo, "StartGame") == savedStart,
      "missing physics anchor leaves the original UI intact")
    controller.DropReadyFruit = drop
    originalSubmit.InitBtn = function() end
    enter()
    assert(not panes[main], "entry fails closed when a required original anchor is missing")
    local untouched = getUpvalue(originalGame.UpdateInfo, "StartGame") == savedStart
    originalSubmit.InitBtn = savedInit
    local setup, failedApply = debug.setupvalue, false
    debug.setupvalue = function(fn, index, value)
      if fn == originalGame.UpdateInfo and debug.getupvalue(fn, index) == "StartGame" and not failedApply then
        failedApply = true
        error("injected failure while committing hooks")
      end
      return setup(fn, index, value)
    end
    enter()
    debug.setupvalue = setup
    assert(failedApply and not panes[main], "partial apply failure also closes the entry")
    assert(getUpvalue(originalGame.UpdateInfo, "StartGame") == savedStart, "failed apply restores the original game closure")

    local faultCalls, log = 0, nil
    local normalPrint = print
    print = function(message, ...)
      if type(message) == "string" and message:find("[Offline]", 1, true) then log = message end
      normalPrint(message, ...)
    end
    debug.setupvalue = function(fn, index, value)
      if fn == originalGame.UpdateInfo and debug.getupvalue(fn, index) == "StartGame" then
        faultCalls = faultCalls + 1
        error(faultCalls == 1 and "persistent hook apply fault" or "persistent hook undo fault")
      end
      return setup(fn, index, value)
    end
    enter()
    debug.setupvalue, print = setup, normalPrint
    assert(not panes[main] and faultCalls == 2, "persistent fault also trips the undo for the same anchor")
    local mainRestored = originalMain.OnInit == savedMainInit
    local serviceRestored = getUpvalue(originalInfoReq, "_ENV") == savedServiceEnv
    assert(getUpvalue(originalGame.UpdateInfo, "StartGame") == savedStart, "rejected anchor did not change StartGame")
    enter()
    assert(panes[main], "entry recovers in the same process after sustained anchor and undo faults")
    assert(mainRestored and serviceRestored, "undo fault does not interrupt the earlier window and service restorations")
    assert(log and log:find("persistent hook apply fault", 1, true) and log:find("persistent hook undo fault", 1, true),
      "installation records the original and rollback errors")
    assert(untouched, "failed initialization never replaces the original game closure")
    UIMgr:CloseWindow(main)
  end
  enter()
  unchanged(before, "first info is read-only")
  local function mainEnvironment()
    return getUpvalue(require(main).UpdateInfo, "_ENV")
  end
  local function info() return mainEnvironment().Activity2_MiniGameData.GetMiniGameInfo() end
  eq(info().miniDailyNum, 0, "original service immediately paints empty mode")
  eq(#info().taskList, 12, "frozen task list")
  eq(crossListeners, 0, "other period listeners stay isolated")
  local function click(name, field) panes[name].Main[field].onClick:Call() end
  local function play(positive)
    -- Fixed input to the host's original RNG path makes the first two fruits equal or distinct.
    local random = math.random
    local draws = 0
    math.random = function(low, high)
      eq(low, 1, "lowest original fruit level")
      eq(high, 5, "highest original fruit level")
      draws = draws + 1
      return (not positive and draws == 2) and 2 or 1
    end
    if not panes[game] then
      click(main, "StartBtn")
      eq(draws, 2, "start uses original random draws")
    end
    local function drop()
      panes[game].Main.RightRegion.PutBtn.onClick:Call()
      tick()
    end
    drop()
    drop()
    world.contact(nil, world.objects[6], world.objects[7])
    if positive then
      drop()
      world.contact(nil, world.objects[6], world.objects[7])
    end
    local expected = positive and 1 or 0
    eq(panes[game].Main.LeftRegion.Integral.NumberTxt.text, expected, "native window displays controller merge score")
    eq(Activity2_MiniGameController.GetElapse(), 0, "original short timer is zero")
    world.contact(nil, world.objects[5], world.objects[6])
    for _ = 1, 4 do tick() end
    math.random = random
    assert(panes[submit], "original controller reached natural submit window")
    return expected
  end
  local ACTIVITY, GAME = 70060502, 70441002
  local function request(name, msg, sequence)
    Net.Send(name, msg, nil, nil, sequence)
    flush()
  end
  local function playRequest(point)
    return {activityId = ACTIVITY, gameId = GAME, playSec = 0, records = {counts = {}, point = point, stamp = 0}}
  end
  local function readAndExpect(point, count)
    local current = snapshot()
    mainEnvironment().Activity2_MiniGameService.MiniGameInfoReq()
    mainEnvironment().Activity2_MiniGameService.MiniGameInfoReq()
    flush()
    unchanged(current, "repeated original reads")
    eq(info().miniHighScore, point, "highest score")
    eq(info().miniScore, count * point, "cumulative score")
    eq(info().miniDailyScore, count * point, "same-day cumulative score")
    eq(info().miniDailyNum, count, "same-day completion count")
    eq(#info().records, count, "persistent record count")
  end
  local function earn()
    play(true)
    click(submit, "CloseBtn")
    flush()
    readAndExpect(1, 1)
  end
  local function daily() panes[main].Main.Botton.TodayTask.onClick:Call() flush() end
  local function taskAt(index)
    for _, task in ipairs(info().taskList) do
      if task.taskId == 70460200 + index then return task end
    end
  end
  local function claim(index)
    ActivityDungeonService.ActivityStageTaskRewardReq(ACTIVITY, taskAt(index).uid, function()
      mainEnvironment().Activity2_MiniGameService.MiniGameInfoReq()
    end)
    flush()
  end
  local function claimFromTaskWindow(index)
    panes[main].Main.Botton.TaskBtn.onClick:Call()
    local list = panes[tasks].Main.TipsList
    local taskId = 70460200 + index
    for pos, task in ipairs(info().taskList) do
      if task.taskId == taskId then
        local rendered = node()
        list.itemRenderer(pos - 1, rendered)
        rendered.Tips.GetBtn.onClick:Call()
        break
      end
    end
    flush()
    click(tasks, "ReturnBtn")
  end
  local function count(itemId)
    for _, item in ipairs(store.load().items) do if item.itemId == itemId then return item.count, item.itemUid end end
    return 0
  end
  local normal, finished, rewarded = ProtoEnum.TASK_STATE.NORMAL, ProtoEnum.TASK_STATE.FINISHED, ProtoEnum.TASK_STATE.REWARD

  if market then
    earn()
    daily()
    eq(count(21001002), 100, "actual original Mini2 daily reward supplies the market")
    UIMgr:CloseToWindow("ActorInfoWindow")
    return dofile(root .. "/tests/lua/offline_historical_market_test.lua")({
      case = case, eq = eq, copy = copy, node = node, panes = panes, lifecycle = lifecycle,
      account = account, settingsPane = settingsPane, flush = flush, notices = notices, replies = replies,
      getUpvalue = getUpvalue, deliverOne = deliverOne,
      prizes = prizes, store = store, disk = disk, pb = pb, waiter = waiter, count = count,
      snapshot = snapshot, unchanged = unchanged, source = source, profilePath = profilePath,
      currentActivity = currentActivity, bootNet = bootNet, now = now, offline = offline,
    })
  end

  if case == "physics-replay" or case == "physics-microsteps" then
    assert(physicsBytecode, "device snapshot requires the original physics bytecode")
    local controller = require("Activity2_MiniGameController")
    eq(debug.getinfo(require(game).HandleMessage, "S").source, "@Activity2MiniGameWindow.lua.bytes",
      "snapshot test uses the original window bytecode")
    eq(debug.getinfo(controller.DropReadyFruit, "S").source, "@Activity2_MiniGameController.lua.bytes",
      "snapshot test uses the original controller bytecode")
    eq(debug.getinfo(World.step, "S").source, "@World.lua.bytes", "snapshot test uses the original solver bytecode")
    local function startHistoricalWorld()
      if panes[game] then
        require(game).HandleMessage(WindowMsgEnum.Activity2_MiniGame.RESET)
      else
        click(main, "StartBtn")
      end
      return assert(getUpvalue(controller.DropReadyFruit, "world"))
    end
    dofile(root .. "/tests/lua/mini2_physics_replay.lua")(
      dofile(root .. "/tests/fixtures/mini2_first_physics_failure.lua"), startHistoricalWorld, case,
      function(instance) dofile(root .. "/patches/lua/OfflineHistoricalMini2Physics.lua").install(instance) end)
    unchanged(before, "device snapshot replay never submits a round")
  elseif case == "ordinary-route" then
    earn()
    local earned = snapshot()
    currentActivity.baseInfo.activityId = ACTIVITY
    local originalInfo, originalDaily, originalTask = false, false, false
    Activity2_MiniGameService.MiniGameInfoReq(function() originalInfo = true end)
    Activity2_MiniGameService.MiniGameGetDailyRewardReq(function() originalDaily = true end)
    ActivityDungeonService.ActivityStageTaskRewardReq(ACTIVITY, taskAt(1).uid, function() originalTask = true end)
    flush()
    assert(not originalInfo and not originalDaily and not originalTask,
      "ordinary same-period service requests cannot enter the history ledger")
    unchanged(earned, "ordinary same-period reads and claims")
    eq(#prizes, 0, "ordinary same-period claims do not emit historical rewards")
    eq(info().miniDailyStat, finished, "historical day award remains claimable")
    eq(taskAt(1).state, finished, "historical task remains claimable")
    local ordinaryTaskEvents, ordinaryReentrantInfo = 0, false
    Net.AddListener("ActivityStageTaskRewardRsp", function() ordinaryTaskEvents = ordinaryTaskEvents + 1 end)
    local show = GetItemTips.Show
    GetItemTips.Show = function(rewards)
      show(rewards)
      Activity2_MiniGameService.MiniGameInfoReq(function() ordinaryReentrantInfo = true end)
    end
    daily()
    claimFromTaskWindow(1)
    eq(count(21001002), 400, "private original history windows still claim both rewards")
    eq(ordinaryTaskEvents, 0, "private task delivery excludes the ordinary activity listener")
    assert(not ordinaryReentrantInfo, "a global service request during a historical callback has no authority")
    GetItemTips.Show = show
    local ordinaryId = Proto.MsgIdByName.ActivityStageTaskRewardRsp
    Net.LuaMsgDispatcher(ordinaryId, pb.encode("Msg", {head = {cmd = ordinaryId, sequence = 0, retCode = 0},
      body = pb.encode("ActivityStageTaskRewardRsp", {changeTask = {{taskId = 70460201, state = finished}}, rewards = {}})}))
    eq(ordinaryTaskEvents, 1, "ordinary shared response still reaches its additional listener")
    eq(currentActivity.taskList[1].state, finished, "ordinary shared response updates the original activity cache")
    eq(taskAt(1).state, rewarded, "ordinary shared response leaves the historical task alone")
    click(main, "ReturnBtn")
    ActivityDungeonData.SaveActivityData(require("OfflineHistoricalMini2").config(), 2)
    OpenWindow(game)
    Time.deltaTime = 0.00001
    tick()
    eq(world.step, World.step, "ordinary original Activity 2 starts without an instance hook")
    eq(world.steps[1], Time.deltaTime, "ordinary original Activity 2 forwards its own step unchanged")
    UIMgr:CloseWindow(game)
  elseif case == "install-retry" then
    earn()
  elseif case == "rounds" then
    request("ActivityPlayMiniGameReq", playRequest(1))
    unchanged(before, "generic request cannot create a round")
    play(true)
    local forged = playRequest(1)
    request("ActivityPlayMiniGameReq", forged)
    unchanged(before, "generic request cannot spend a finished round")
    local random = math.random
    math.random = function() return 1 end
    click(submit, "AgainBtn")
    flush()
    math.random = random
    local replayed = world
    Time.deltaTime = 0.0002
    tick()
    eq(#replayed.steps, 0, "Again also starts a protected world")
    Time.deltaTime = 0.6
    local firstMsg, firstSeq = latestRequest, latestSequence
    eq(firstMsg.playSec, 0, "original submit keeps floor zero")
    readAndExpect(1, 1)
    local afterFirst = snapshot()
    request("ActivityPlayMiniGameReq", firstMsg, firstSeq + 0.0)
    request("ActivityPlayMiniGameReq", firstMsg)
    firstMsg.records.point = 2147483648
    request("ActivityPlayMiniGameReq", firstMsg)
    eq(replies[#replies].head.retCode, -1000, "mutated captured request fails range and score validation")
    firstMsg.records.point = 1
    unchanged(afterFirst, "same round at both same and new sequences")
    play(true)
    click(submit, "CloseBtn")
    flush()
    readAndExpect(1, 2)
    eq(latestRequest.playSec, 0, "second round has same original duration")
    eq(info().taskList[2].state, finished, "second lifetime tier becomes eligible")
    eq(info().taskList[3].state, normal, "third lifetime tier stays locked")
    panes[main].Main.Botton.RecordBtn.onClick:Call()
    local list = panes[records].Main.TipsList
    eq(list.numItems, 2, "original record window renders both legitimate rounds")
    local rendered = node()
    list.itemRenderer(0, rendered)
    eq(rendered.Tips.WordTxt.text, T(20494, 1), "original record text uses actual saved score")
    click(records, "ReturnBtn")
    eq(count(21000004), 5, "no energy clock write through history")
    eq(broadcasts, 0, "score writes never broadcast inventory")
  elseif case == "rewards" then
    earn()
    eq(info().miniDailyStat, finished, "first harvest exposes the original daily claim")
    eq(info().taskList[1].state, finished, "first task is eligible")
    eq(info().taskList[2].state, normal, "second task is ineligible")
    assert(math.type(info().taskList[1].uid) == "integer" and info().taskList[1].uid > 2 ^ 53)
    local ineligible = snapshot()
    claim(2)
    unchanged(ineligible, "ineligible task")
    daily()
    eq(prizes[1][1].item.count, 100, "original daily success listener displays awarded items")
    local amount, uid = count(21001002)
    eq(amount, 100, "daily token inventory")
    eq(uid, 9007199254741000, "reward item UID remains exact")
    claimFromTaskWindow(1)
    eq(count(21001002), 400, "task token stacks")
    eq(count(21010102), 10, "task secondary reward")
    eq(ActorData.GetItemCount(21001002), 400, "original cached inventory also sees the reward")
    eq(#prizes, 2, "shared original task consumer shows one additional popup")
    eq(info().miniDailyStat, rewarded, "daily reward state refreshes")
    eq(taskAt(1).state, rewarded, "task state refreshes")
    local claimed = snapshot()
    local dailyRequest = lastDaily
    request("ActivityRewardMiniGameReq", dailyRequest, lastDailySeq)
    eq(replies[#replies].body.rewards[1].item.count, 100, "original daily receipt wins for same sequence")
    request("ActivityStageTaskRewardReq", lastClaim, lastClaimSeq)
    eq(replies[#replies].body.changeTask[1].state, rewarded, "original task receipt wins for same sequence")
    request("ActivityRewardMiniGameReq", dailyRequest)
    request("ActivityStageTaskRewardReq", lastClaim)
    unchanged(claimed, "repeat claims with new sequences")
    eq(#prizes, 2, "no repeat reward notifications")
    eq(otherTasks[1].state, 0, "historical task never edits currently selected original cache")
  elseif case == "boundaries" then
    click(main, "StartBtn")
    local current = world
    Time.deltaTime = 0.0002
    tick()
    eq(#current.steps, 0, "controller withholds an incomplete physics step")
    click(game, "CloseBtn")
    Time.deltaTime = 0.02
    tick()
    eq(#current.steps, 0, "original pause suppresses physics updates")
    cancel()
    eq(world, current, "cancelling exit retains controller world")
    tick()
    eq(current.steps[1], 0.0002 + Time.deltaTime, "resume spends the same world's pending time")
    local token = {}
    local values = table.pack(current:step(Time.deltaTime, token, nil))
    eq(values.n, 2, "forwarded step preserves trailing nil returns")
    eq(values[1], token, "forwarded step preserves original results")
    panes[game].Main.RightRegion.PutBtn.onClick:Call()
    eq(#world.objects, 6, "after cancel the original controller accepts another drop")
    Time.deltaTime = 0.0003
    tick()
    UIMgr:CloseToWindow(main)
    eq(getUpvalue(Activity2_MiniGameController.DropReadyFruit, "world"), nil, "original close releases the world")
    click(main, "StartBtn")
    assert(world ~= current, "new round owns a new world")
    Time.deltaTime = 0.001
    tick()
    eq(world.steps[1], Time.deltaTime, "new round starts without the released world's pending time")
    Time.deltaTime = 0.6
    click(game, "CloseBtn")
    confirm()
    assert(not panes[game], "confirmed unverified exit returns to menu")
    unchanged(before, "instant exit does not settle")
    play(false)
    click(submit, "CloseBtn")
    flush()
    assert(not panes[submit] and not panes[game], "zero-score outcome still allows exit")
    unchanged(before, "zero-score outcome does not settle")
    earn()
    play(true)
    click(submit, "AgainBtn")
    flush()
    readAndExpect(1, 2)
    assert(not panes[game], "again after second harvest offers safe exit")
    click(main, "StartBtn")
    assert(not panes[game], "third round is deferred")
    local closed = snapshot()
    now = now + 86400
    daily()
    claimFromTaskWindow(1)
    unchanged(closed, "cross-day gate preserves earned state without awarding")
    readAndExpect(1, 2)
    click(main, "ReturnBtn")
    assert(not panes[main], "main window remains closable")
  elseif case == "rollback" then
    play(true)
    local write = disk.File.WriteAllText
    disk.File.WriteAllText = function(path, bytes)
      if path == profilePath .. ".tmp" then error("injected profile write failure") end
      return write(path, bytes)
    end
    click(submit, "CloseBtn")
    flush()
    unchanged(before, "failed atomic score write")
    assert(panes[submit], "failed write retains original submit panel for retry")
    eq(info().miniDailyNum, 0, "no success refresh")
    disk.File.WriteAllText = write
    click(submit, "CloseBtn")
    flush()
    readAndExpect(1, 1)
    local saved = snapshot()
    disk.File.WriteAllText = function() error("injected award write failure") end
    daily()
    claimFromTaskWindow(1)
    disk.File.WriteAllText = write
    unchanged(saved, "failed award write rolls back claims and inventory")
    eq(#prizes, 0, "failed writes emit no original rewards")
    eq(broadcasts, 0, "failed writes emit no inventory broadcast")
    eq(info().taskList[1].state, finished, "task remains retryable")
    eq(info().miniDailyStat, finished, "daily reward remains retryable")
  elseif case == "isolation" then
    eq(Activity2_MiniGameData.GetMiniGameInfo().gameId, 777, "main mode leaves original activity cache available")
    earn()
    local uid = info().taskList[1].uid
    local originalRound = latestRequest
    local initialRefresh = mainEnvironment().Activity2_MiniGameService.MiniGameInfoReq
    local oldDaily = panes[main].Main.Botton.TodayTask.onClick.click
    initialRefresh(function() error("stale original callback ran") end)
    click(main, "ReturnBtn")
    local closed = snapshot()
    row.AdaptBtn.onClick:Call()
    oldDaily()
    flush()
    unchanged(closed, "previous window callback cannot claim after reopening")
    eq(info().miniDailyStat, finished, "fresh generation receives its own historical response")
    click(main, "ReturnBtn")
    eq(ActivityDungeonData.GetShowId(), 2, "original show ID remains selected")
    eq(ActivityDungeonData.GetActivityInfo(), currentActivity, "original activity selection restored")
    eq(ActivityDungeonData.GetActivityData().id, 777, "original activity config restored")
    eq(Activity2_MiniGameData.GetMiniGameInfo().gameId, 777, "closing leaves original mini cache available")
    local saved = snapshot()
    request("ActivityGetMiniGameReq", {activityId = 70060503, gameId = 70441003})
    request("ActivityStageTaskRewardReq", {activityId = 70060503, taskUid = uid})
    unchanged(saved, "different activity never touches this ledger")
    local Profile = require("OfflineProfile")
    local alternate = Profile.new_store("research-alternate")
    alternate.save(seeded)
    local productionOpen = io.open
    io.open = function(path, mode)
      if path == "/mem/StarfallOffline/profile-slot.txt" then
        return {read = function() return "research-alternate" end, close = noop}
      end
      return productionOpen(path, mode)
    end
    local function reboot()
      for _, name in ipairs({main, game, submit, tasks, records, "Activity2_MiniGameScriptList",
          "Activity2_MiniGameService", "Activity2_MiniGameData", "Activity2_MiniGameController",
          "OfflineBootstrap"}) do package.loaded[name] = nil end
      waiter.Destroy()
      bootNet()
      local boot = require("OfflineBootstrap")
      boot.installHistoricalMenu(account)
      account.UpdateAccount()
      settingsPane.children[4].AdaptBtn.onClick:Call()
      flush()
      return boot
    end
    local alternateBoot = reboot()
    assert(alternateBoot.store.load())
    eq(info().miniDailyNum, 0, "other Profile slot has empty state")
    assert(info().taskList[1].uid ~= uid, "other slot has its own exact task identity")
    local alternateRevision = alternateBoot.store.revision()
    request("ActivityPlayMiniGameReq", originalRound)
    eq(info().miniDailyNum, 0, "old process round cannot settle in another slot")
    eq(alternateBoot.store.revision(), alternateRevision, "foreign permit writes nothing")
    click(main, "ReturnBtn")
    io.open = productionOpen
    reboot()
    eq(info().miniDailyNum, 1, "new process instance recovers original record")
    eq(info().taskList[1].uid, uid, "task UID survives reload")
  else
    error("unknown case " .. case)
  end
  eq(crossListeners, 0, "shared message listeners for other periods never receive local responses")
  print("HISTORICAL_MINI2_OK " .. case)
end
