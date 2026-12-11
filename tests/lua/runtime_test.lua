local root, reference, persistent, case = table.unpack(arg)
package.path = root .. "/runtime/?.lua;" .. reference .. "/outputs/game-source-134405/?.lua;" .. package.path

local function read(path)
  local file = assert(io.open(path, "rb"))
  local content = file:read("a")
  file:close()
  return content
end

local function write(path, content)
  local file = assert(io.open(path, "wb"))
  assert(file:write(content))
  file:close()
end

local status = io.open(root .. "/runtime/StandaloneJson.lua", "rb")
assert(status, "standalone runtime is missing")
status:close()
local Json = require("StandaloneJson")

if case == "json" then
  local original = [[{"map":{"9007199254740993":9223372036854775807,"1":-9223372036854775808,"01":null},"empty":[],"object":{},"name":"\u5355\u673a\ud83d\ude80"}]]
  local decoded = Json.decode(original)
  assert(decoded.map["9007199254740993"] == math.maxinteger)
  assert(decoded.map["1"] == math.mininteger and decoded.map["01"] == Json.null)
  assert(decoded.name == "单机🚀")
  local roundtrip = Json.encode(decoded)
  assert(roundtrip:find('"empty":[]', 1, true) and roundtrip:find('"object":{}', 1, true))
  assert(Json.decode(roundtrip).map["9007199254740993"] == math.maxinteger)
  assert(Json.decode(Json.encode({[1] = 5, [9007199254740993] = 6}))["9007199254740993"] == 6)
  assert(not pcall(Json.decode, "9223372036854775808"))
  assert(not pcall(Json.decode, '{"1":0,"1":1}'))
  print("RUNTIME_OK " .. case)
  return
end

-- The isolated fixture replaces only the Java/SQLite side of the file contract.
local seed = Json.decode(read(root .. "/config/local-seed.json"))
local revision, session, storageError, dispatches = 1, 0, nil, {}
local stored = Json.decode(Json.encode(seed))
local bridgePath = persistent .. "/StarfallStandalone/"
local requestPath = bridgePath .. "bridge-request.json"
local ackPath = bridgePath .. "bridge-ack.json"
local responsePath = bridgePath .. "bridge-response.json"
local fixtureState = persistent .. "/fixture-state.json"
local previousCreateStamp, previousRequestId
if case == "restart" then
  local saved = Json.decode(read(fixtureState))
  revision, session, stored = saved.revision, saved.session, saved.profile
  assert(session == 1)
  previousCreateStamp = stored.actor.createStamp
  previousRequestId = saved.lastRequestId
end
local function dispatch(req)
  dispatches[#dispatches + 1] = req.op
  local failure = storageError
  if not failure then
    if req.op == "beginSession" then
      revision, session = revision + 1, session + 1
    elseif req.op == "save" then
      if req.expectedRevision == revision then
        stored = req.profile
        revision = revision + 1
      else
        failure = "REVISION_CONFLICT"
      end
    else
      assert(req.op == "load")
    end
  end
  local rsp = failure and {id = req.id, ok = false, error = failure}
    or {id = req.id, ok = true, revision = revision, session = session, profile = stored}
  return rsp
end

local clock, ticks, lastRequestId, pending = 0, 0, previousRequestId, nil
local firstNonce
local function hostTick(delay)
  assert(delay > 0, "the bridge must wait between polls")
  clock, ticks = clock + delay, ticks + 1
  if pending then
    local id = pending.id
    if case == "store-commit" then write(responsePath, Json.encode(pending)) end
    if case == "store-ack-error" then
      write(ackPath, Json.encode({id = id, ok = false, error = "FIXTURE_ROLLBACK"}))
    elseif case == "store-ack-mismatch" then
      write(ackPath, Json.encode({id = "stale-request", ok = true}))
    elseif case ~= "store-ack-timeout" then
      write(ackPath, Json.encode({id = id, ok = true}))
    end
    pending = nil
  end
  local request = io.open(requestPath, "rb")
  if not request then return end
  local payload = request:read("a")
  request:close()
  local parsed = Json.decode(payload)
  if parsed.id == lastRequestId then return end
  local nonce = assert(parsed.id:match("^(.+)%-%d+$"), "the request needs a startup nonce and sequence")
  if firstNonce then assert(nonce == firstNonce) end
  firstNonce = nonce
  if previousRequestId then assert(nonce ~= previousRequestId:match("^(.+)%-%d+$")) end
  lastRequestId = parsed.id
  pending = dispatch(parsed)
  if case == "store-response-mismatch" then
    write(responsePath, Json.encode({id = "stale-request", ok = true, profile = stored, revision = revision, session = session}))
  elseif case == "store-commit" then
    local uncommitted = Json.decode(Json.encode(pending))
    uncommitted.profile.actor.name = "pre-commit fixture data"
    write(responsePath, Json.encode(uncommitted))
  else
    write(responsePath, Json.encode(pending))
  end
end

local userWarnings = {}
CS = {
  UnityEngine = {
    Application = {persistentDataPath = persistent},
    Time = setmetatable({}, {__index = function(_, name)
      assert(name == "realtimeSinceStartup")
      return clock
    end}),
    AndroidJavaClass = function() error("the child host classloader is inaccessible to xLua") end,
  },
  SDKManager = {Instance = {UseSDK = true}},
  xasset = {Assets = {Updatable = true}},
  LuaSocketManager = {Singleton = {
    InitLua = function() end,
    Connect = function() error("socket connect attempted") end,
    Send = function() error("socket send attempted") end,
    Close = function() end,
  }},
  VideoManager = {Singleton = {}},
}

local function startStore(pause)
  return require("StandaloneStore").new(persistent, Json, pause or hostTick)
end

if case == "store" then
  local store, rival = startStore(), startStore()
  assert(store:load().profile.actor.uin == 10001)
  assert(store:beginSession().session == 1 and rival:beginSession().session == 2)
  stored.map = {[1] = math.mininteger, [9007199254740993] = math.maxinteger}
  local snapshot = rival:load()
  local oldProfile = store:load()
  snapshot.profile.settings = "{\"musicOn\":true}"
  assert(rival:save(snapshot.profile, snapshot.revision).profile.settings == snapshot.profile.settings)
  local result, err = store:save(oldProfile.profile, oldProfile.revision)
  assert(result == nil and err == "REVISION_CONFLICT")
  local roundTrip = store:load().profile.map
  assert(roundTrip["1"] == math.mininteger and roundTrip["9007199254740993"] == math.maxinteger)
  print("RUNTIME_OK " .. case)
  return
elseif case:match("^store%-") then
  local store = startStore()
  if case == "store-commit" then
    write(ackPath, '{"id":"previous-process","ok":true}')
    local result, err = store:load()
    assert(result, "file bridge must wait for a committed response; got " .. tostring(err))
    assert(result.profile.actor.name == "单机玩家" and ticks == 2)
  elseif case == "store-in-flight" then
    local rival = startStore()
    local guarded = startStore(function(delay)
      local result, err = rival:load()
      assert(result == nil and err == "BRIDGE_BUSY", "another request was allowed in flight")
      hostTick(delay)
    end)
    local result, err = guarded:load()
    assert(result and result.profile.actor.uin == 10001, tostring(err))
    assert(#dispatches == 1 and ticks == 2)
  elseif case == "store-late-ack" then
    local late = startStore(function(delay)
      hostTick(delay)
      if ticks == 2 then clock = clock + 6 end
    end)
    local result, err = late:load()
    assert(Json.decode(read(ackPath)).id == lastRequestId, "the late acknowledgment was not published")
    assert(result == nil and err == "BRIDGE_ACK_TIMEOUT", "a matching acknowledgment arrived after the deadline")
  else
    local expected = ({["store-ack-error"] = "FIXTURE_ROLLBACK", ["store-ack-timeout"] = "BRIDGE_ACK_TIMEOUT",
      ["store-ack-mismatch"] = "BRIDGE_ACK_MISMATCH", ["store-response-mismatch"] = "BRIDGE_RESPONSE_INVALID",
      ["store-request-io"] = "BRIDGE_REQUEST_IO", ["store-ack-io"] = "BRIDGE_ACK_IO"})[case]
    local result, err = store:load()
    assert(result == nil and err == expected, "expected " .. expected .. ", got " .. tostring(err))
    if case == "store-ack-timeout" or case == "store-ack-mismatch" then
      assert(ticks > 2 and ticks < 400 and clock >= 3 and clock < 10, "out-of-bounds acknowledgment wait")
      assert(Json.decode(read(responsePath)).id == lastRequestId, "the early response was not published")
    elseif case == "store-request-io" or case == "store-ack-io" then
      assert(ticks == 0 and #dispatches == 0)
    else
      assert(ticks == 2)
    end
  end
  print("RUNTIME_OK " .. case)
  return
end

local originalRequire = require
-- The existing host wire codec uses the original Protoc parser and schema.
-- The released runtime uses the native pb module from Unity.
local parser = require("Protoc")
local pb, protoc = dofile(reference .. "/tests/lua/music_host_pb.lua")(parser.new())
package.loaded.pb = pb
package.loaded.Protoc = protoc
Proto = require("Proto")

local beginHome, queue, waiting, loginVisible = 0, {}, false, true
local activeUpdates = {}
local windows = {LoginWindow = {name = "LoginWindow"}, HomeWindow = {name = "HomeWindow"},
  NetCheckWindow = {name = "NetCheckWindow"}, AdventureWindow = {name = "AdventureWindow"},
  MultipleWindow = {name = "MultipleWindow"}, BattleUIWindow = {name = "BattleUIWindow"},
  MiniGameBattleUIWindow = {name = "MiniGameBattleUIWindow"}}
WinResConfig = windows
UILayer = {MainUI = 1, NetCheck = 2}
WindowMsgEnum = {Common = {E_MSG_ITEM_CHANGE = 1}, Adventure = {REFRESH_MAP = 2},
  NetCheckWindow = {E_MSG_FORCE_SHOW = 1}, SignWindow = {UPDATE_MULTIPLE = 1}, HomeWindow = {START_GUIDE = 1}}
function OpenWindow(name)
  if name == "NetCheckWindow" then waiting = true end
  if name == "HomeWindow" then beginHome = beginHome + 1 end
  if name == "LoginWindow" then loginVisible = true end
end
UIMgr = {
  IsWindowOpen = function(_, name)
    return name == "NetCheckWindow" and waiting or name == "LoginWindow" and loginVisible
  end,
  IsWindowInList = function() return false end,
  CloseWindow = function(_, name) if name == "LoginWindow" then loginVisible = false end end,
  CloseAllWindow = function() waiting, loginVisible = false, false end,
  ReloadPackages = function() end,
  HideWindow = function(_, name) if name == "NetCheckWindow" then waiting = false end end,
  GetLayerRoot = function() end,
  SendBroadcastMessage = function() end,
  SendWindowMessage = function() end,
}
UIUtil = {ChangeLoginScreenEffectIn = function(callback)
  if case == "dispatch-after-deferred" then
    queue[#queue + 1] = callback
  else
    callback()
  end
end}
Time = {realtimeSinceStartup = 0, timeScale = 1}
Application, RuntimePlatform = {platform = 1}, {Android = 1, IPhonePlayer = 2}
SystemInfo = {graphicsDeviceID = 0, graphicsDeviceVendorID = 0}
LuaUtil = {GetDeviceId = function() return "host-fixture" end, GetChannel = function() return "host-fixture" end}
LeanTween = {delayedCall = function(delay, callback)
  queue[#queue + 1] = function()
    hostTick(delay)
    Time.realtimeSinceStartup = clock
    callback()
  end
  return {setIgnoreTimeScale = function(_, ignore) assert(ignore == true) end}
end}
UpdateManager = {AddRegularUpdateWithParams = function() end, AddRegularUpdate = function() end,
  AddUpdateHandler = function(callback) activeUpdates[callback] = true end,
  RemoveUpdateHandler = function(callback) activeUpdates[callback] = nil end}
FloatTipsUtil = {ShowWarnTips = function(reason) userWarnings[#userWarnings + 1] = reason end}
SettingUtil = {ParseSetting = function() end, UpdateFPS = function() end}
RedDotData = {Init = function() end, Clear = function() end}
RedDotMgr = {UpdateNode = function() end}
RED_DOT_DATA_TYPE = {CARD = 1, ADVENTURE = 2}
GuideMgr = {Init = function() end, ClearData = function() end}
function T(id) return tostring(id) end
function PrintTable() end
function printError() end
function printWarning() end
function SimpleCopy(source)
  local result = {}
  for key, value in pairs(source) do result[key] = value end
  return result
end
function MergeTable(target, source)
  for key, value in pairs(source) do target[key] = value end
end
function Split(value, separator)
  local result = {}
  for part in (value .. separator):gmatch("(.-)" .. separator) do result[#result + 1] = part end
  return result
end
function GetAddAttrList(source)
  local result = {}
  for _, attr in ipairs(source or {}) do
    local value, id, percent = table.unpack(Split(attr, ":"))
    result[tonumber(id)] = {value = tonumber(value), valuePer = tonumber(percent)}
  end
  return result
end
function table.contain(list, value)
  for _, candidate in pairs(list) do if candidate == value then return true end end
  return false
end
FEATURE_ENUM = {DAILY_TASK = -1, ADVENTURE_RAID = -2, HOME_EXPLORE = -3,
  TIME_LIMITED_TOWER = -4, HOME_STORY = -5}
OprRecordUtil = {Clear = function() end}
FriendData = {InitFriendData = function() end}
AbyssExploreData = {SetManorInfo = function() end}
DailyTaskData = {InitTaskData = function() end}
MusicPlaybackData = {Clear = function() end}
SealData = {UpdateSealInfo = function() end}
function ld(_, callback) if callback then callback() end end
for _, name in ipairs({"LoadSensitiveWord", "Land_LandByName", "Land_LandTestByName"}) do
  package.loaded[name] = true
end
TableData = require("TableData")
EnterClampUtil = require("EnterClampUtil")
Net = require("Net")
for _, name in ipairs({"ActorData", "ActorService", "ActorMgr", "AdventureData", "AdventureService", "CardData",
    "CardService", "CardMgr", "PlotPlayData", "PlotPlayService", "SignData", "SignService", "StoryMgr", "StoryService"}) do
  originalRequire(name)
end
DailySupplyData = originalRequire("DailySupplyData")
DailySupplyService = originalRequire("DailySupplyService")
DailySupplyService.Init()
SealService = originalRequire("SealService")
local waiter = originalRequire("MsgWaiter")
local function drain()
  local step = 0
  while #queue > 0 do
    step = step + 1
    assert(step <= 100, "response loop did not settle")
    table.remove(queue, 1)()
  end
end

dofile(persistent .. "/o")

local failedDispatch = case == "dispatch-before" or case == "dispatch-after" or case == "dispatch-after-deferred"
    or case == "last-dispatch-after"
local failedLogin = failedDispatch or case == "encode-enter" or case == "last-initial-reply"
local didFault = false
if case == "encode-enter" then
  local encode = pb.encode
  function pb.encode(name, body)
    if not didFault and name == "EnterGameRsp" then
      didFault = true
      return nil, "fixture rejected the login body"
    end
    return encode(name, body)
  end
elseif failedDispatch then
  local originalDispatch = Net.LuaMsgDispatcher
  local id = case == "last-dispatch-after" and Proto.MsgIdByName.GetStoryMonsterListRsp or Proto.MsgIdByName.EnterGameRsp
  function Net.LuaMsgDispatcher(message, data)
    if didFault or message ~= id then return originalDispatch(message, data) end
    didFault = true
    if case == "dispatch-before" then error("fixture before the original dispatcher") end
    originalDispatch(message, data)
    error("fixture after the original dispatcher")
  end
elseif case == "last-initial-reply" then
  local saveStoryId = StoryMgr.SaveStoryId
  function StoryMgr.SaveStoryId(ids)
    if not didFault and ActorMgr.necessaryInfoSuccess then
      didFault = true
      error("fixture in the final original consumer after waiter resolution")
    end
    return saveStoryId(ids)
  end
end

local loginWindow = originalRequire("LoginWindow")
if case == "cancel-bridge" then
  loginWindow.OnShowAnimationEnd()
  table.remove(queue, 1)()
  assert(#dispatches == 1 and dispatches[1] == "load")
  LoginMgr.StopGame()
  drain()
  assert(session == 0 and #dispatches == 1 and beginHome == 0 and not waiting and not Net.IsConnect())
  loginWindow.ClickEnterGame()
  drain()
  assert(session == 1 and beginHome == 1 and not waiting and ActorData.GetUin() == 10001)
elseif failedLogin then
  loginWindow.OnShowAnimationEnd()
  drain()
  assert(didFault, "the startup response fault was not triggered")
  assert(beginHome == 0, "failed startup opened the home window")
  assert(not Net.IsConnect(), "failure left the connection active")
  assert(not Net.reconnectEnable and not Net.resendEnable, "failure left retries active")
  assert(next(activeUpdates) == nil, "failed startup left the heartbeat running")
  assert(not waiting and #waiter.waitMsgTable == 0, "failed startup left a waiter")
  assert(ActorMgr.loadProgressTable == nil and ActorMgr.msgCompleteCallBack == nil and not ActorMgr.necessaryInfoSuccess)
  assert(ActorData.GetUin() == nil and loginVisible and LoginMgr.canTouch and #userWarnings > 0)
  loginWindow.OnShowAnimationEnd()
  loginWindow.OnShowAnimationEnd()
  drain()
  assert(session == 1 and beginHome == 0, "the rebuilt window automatically retried the failed login")
  loginWindow.ClickEnterGame()
  drain()
  assert(session == 2 and beginHome == 1 and ActorMgr.necessaryInfoSuccess, "manual retry did not reach home")
  assert(Net.IsConnect() and activeUpdates[LoginMgr.HeartBeatCheckLoop])
  assert(not waiting and #waiter.waitMsgTable == 0 and ActorData.GetUin() == 10001)
elseif case == "broken-storage" or case == "broken-seed" then
  local reason = "STORE_FAILURE"
  if case == "broken-storage" then
    storageError = reason
  else
    reason = "INVALID_CARD_CONFIG"
    stored.cards[1].cardId = -1
  end
  local calls = #dispatches
  loginWindow.OnShowAnimationEnd()
  drain()
  assert(beginHome == 0 and not Net.IsConnect() and not waiting)
  assert(#dispatches == calls + 1 and session == 0 and revision == 1 and #userWarnings > 0)
  assert(read(persistent .. "/StarfallStandalone/diagnostics/lua.log"):find(reason, 1, true))
else
  loginWindow.OnShowAnimationEnd()
  assert(beginHome == 0 and #queue > 0, "delivery must follow waiter registration")
  drain()
  assert(beginHome == 1 and ActorMgr.necessaryInfoSuccess)
  assert(next(PlotPlayData.finishedPlotList) == nil and next(SignData.signInAct) == nil)
  assert(AdventureData.GetSceneData(ProtoEnum.SCENE_TYPE.MAIN_LINE).currentStage == 50110101)
  assert(ActorData.GetUin() == 10001 and ActorData.GetName() == "单机玩家")
  assert(#waiter.waitMsgTable == 0 and not waiting)
  local card = assert(CardData.GetCardDataById(10000101))
  assert(card.uin == 10001 and card.level == 1 and card.cardUid > 0)
  assert(card.attributes[ProtoEnum.ATTR_ID.MAX_HP] > 0 and next(card.skill2Level))
  assert(card.power > 0, "configured starter power must be populated")
  assert(card.attributes[ProtoEnum.ATTR_ID.MAX_HP] == CardData.CalculatorCardAttr(card, {})[ProtoEnum.ATTR_ID.MAX_HP])
  assert(CardData.GetCardDataByUid(card.cardUid) == card and #CardData.GetSortCardList(ActorData.GetCardList()) > 0)
  CardMgr.InitData(card.cardId)
  assert(CardMgr.cardInfoData == card and CardMgr.CardGradeUpData and CardMgr.cardLevelUpCostData and CardMgr.cardQualityUpData)
  assert(CS.SDKManager.Instance.UseSDK == false and CS.xasset.Assets.Updatable == false)
  assert(session == (case == "restart" and 2 or 1))
  if case == "refusal" then
    local errors = 0
    for _, name in ipairs({"ChangeNameReq", "NeverDeclaredReq"}) do
      Net.Send(name, {name = "Cannot persist"}, function() error("unexpected success") end, function(code)
        assert(code == ProtoEnum.RET_CODE.RC_NO_MSG_HANDLER)
        errors = errors + 1
      end)
      drain()
      assert(#waiter.waitMsgTable == 0 and not waiting)
      assert(stored.actor.name == "单机玩家" and ActorData.GetName() == "单机玩家")
    end
    assert(errors == 2 and #userWarnings >= 2)
  else
    local saved = Json.decode(read(responsePath))
    assert(saved.profile.actor.uin == ActorData.GetUin())
    assert(stored.actor.name == "单机玩家")
    assert(stored.actor.createStamp > 0 and stored.actor.createStamp == ActorData.GetCreateStamp())
    if case == "restart" then
      assert(stored.actor.createStamp == previousCreateStamp)
      assert(table.concat(dispatches, ",") == "load,beginSession")
    else
      saved.lastRequestId = lastRequestId
      write(fixtureState, Json.encode(saved))
    end
  end
end

print("RUNTIME_OK " .. case)
