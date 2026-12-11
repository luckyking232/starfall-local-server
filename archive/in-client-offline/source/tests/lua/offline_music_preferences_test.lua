return function(root, case, directory, eq, setBootSession)
  local source = root .. "/outputs/game-source-134405/"
  package.path = source .. "?.lua;" .. package.path
  local function noop() end
  local function array(actual, expected, label)
    assert(type(actual) == "table", label .. " must be an array")
    eq(#actual, #expected, label .. " length")
    for index, id in ipairs(expected) do eq(actual[index], id, label .. " position " .. index) end
  end
  local function node()
    local methods = {Center = noop, ScrollToView = noop}
    function methods:GetChild(name) return self[name] end
    return setmetatable({numChildren = 0, selectedIndex = 0}, {__index = function(self, key)
      local value = methods[key] or (key == "onClick" or key == "onChanged") and {
        Set = function(event, callback) event.click = callback end, Clear = noop,
      } or node()
      self[key] = value
      return value
    end})
  end

  package.preload.pb = nil
  local parser = dofile(source .. "Protoc.lua")
  local pb, protoc = dofile(root .. "/tests/lua/music_host_pb.lua")(parser)
  package.loaded.pb, package.loaded.Protoc = pb, protoc
  package.loaded.Proto = dofile(source .. "Proto.lua")
  package.loaded.ErrorCode = {DealError = noop}
  package.loaded.HomeMusic_MusicWindowByName = true
  package.preload.MsgWaiter = nil
  for _, name in ipairs({"OfflineProfile", "OfflineArchive", "OfflineEnergy", "OfflineExploration"}) do
    package.preload[name] = nil
  end
  package.preload.OfflineExploration = function()
    return {new = function() return {handlers = {}, initialize_profile = noop} end}
  end
  local progressCalls = 0
  package.preload.OfflineProgress = function()
    return {new = function() return {record = function() progressCalls = progressCalls + 1 end} end}
  end
  local Energy = require("OfflineEnergy")
  local newEnergy, clockCalls = Energy.new, 0
  function Energy.new(...)
    local energy = newEnergy(...)
    local sync = energy.sync_time
    energy.sync_time = function(...)
      clockCalls = clockCalls + 1
      return sync(...)
    end
    return energy
  end
  Json = require("Json")
  TableData = require("TableData")
  local hostCS, hostPrint = CS, print
  CS = nil
  dofile(source .. "Util.lua")
  CS, print = hostCS, hostPrint
  Language = {wordConfigName = "BaseWord_cn"}
  PrintTable, printWarning, printError = noop, noop, noop
  t_sort = table.sort
  COMMON_ITEM_ID = {ENERGY = 21000004}
  WinResConfig = {NetCheckWindow = {name = "waiting"}, MusicWindow = {name = "music"}}
  UILayer, FairyGUI = {NetCheck = 1}, {ButtonMode = {Check = 1}}
  local hiddenWaiters = 0
  OpenWindow = noop
  function UIMgr:HideWindow(name)
    if name == WinResConfig.NetCheckWindow.name then hiddenWaiters = hiddenWaiters + 1 end
  end
  UIUtil.SetText, UIUtil.SetObjectToUI = noop, noop
  RED_DOT_DATA_TYPE, PLAYER_PREF_ENUM = {STORY = 1}, {MUSIC_PLAYBACK_FIRST_EXTEND_LIST = 1}
  RedDotMgr.AddNode, RedDotMgr.UpdateNodeByWindowName, RedDotMgr.RemoveNode = noop, noop, noop
  PlayerPrefsUtil = {GetInt = function(_, value) return value end, SetInt = noop}
  ResourceManager = {LoadTexture = noop, Instantiate = function() return {} end, UnloadTexture = noop}
  SkeletonAnimationUtil = {SetAnimation = noop, StopAnimation = noop}
  ChangeUIController = function(widget, controller, index) widget[controller] = index end
  CS.LuaSocketManager = {Singleton = {InitLua = noop, Send = function() error("unexpected socket") end}}
  Application = CS.UnityEngine.Application
  CS.System = {IO = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(directory)}
  local disk = CS.System.IO.File
  local write, copy, writes, failWrite, failCopy = disk.WriteAllText, disk.Copy, 0, false, false
  function disk.WriteAllText(path, bytes)
    writes = writes + 1
    if failWrite and path:match("/profile%.json%.tmp$") then error("injected write failure") end
    return write(path, bytes)
  end
  function disk.Copy(from, to)
    if failCopy and from:match("/profile%.json%.tmp$") then
      write(to, "partial")
      error("injected primary overwrite failure")
    end
    return copy(from, to)
  end
  local pending, commands = {}, {}
  function LeanTween.delayedCall(delay, callback) pending[#pending + 1] = {delay = delay, callback = callback} end
  local function take()
    for index, call in ipairs(pending) do
      if call.delay == 0.001 then
        table.remove(pending, index)
        return call.callback
      end
    end
    error("no pending response")
  end
  local function flush()
    while #pending > 0 do
      local first = 1
      for index, call in ipairs(pending) do
        if call.delay < pending[first].delay then first = index end
      end
      table.remove(pending, first).callback()
    end
  end

  Net = dofile(source .. "Net.lua")
  package.loaded.Net = Net
  local dispatch = Net.LuaMsgDispatcher
  function Net.LuaMsgDispatcher(id, envelope)
    local message = pb.decode("Msg", envelope)
    local name = assert(Proto.MsgNameByID[id])
    commands[#commands + 1] = {name = name, head = message.head, bytes = message.body, body = pb.decode(name, message.body)}
    return dispatch(id, envelope)
  end
  local waiter = require("MsgWaiter")
  dofile(source .. "ActorData.lua")
  Net.AddListener(Proto.MsgName.GetStoryListRsp, ActorService.DealGetStoryListRsp)
  MusicPlaybackData = require("MusicPlaybackData")
  MusicPlaybackService = require("MusicPlaybackService")
  MusicPlaybackMgr = require("MusicPlaybackMgr")
  SoundUtil = require("SoundUtil")
  dofile(source .. "StoryMgr.lua")
  StoryMgr.GetPlotData, StoryMgr.GetCgData = noop, noop
  local ui = node()
  GetHomeMusic_MusicWindowUis = function() return ui end
  local musicWindow = require("MusicWindow")

  local DEFAULT, A, B, C, D, STORY = 70160002, 70160001, 70160003, 70160004, 70160005, 70030001
  local UIN, ITEM_UID = 9007199254740993, 9007199254741193
  local now, hostTime = 1700000000, os.time
  os.time = function(date) return date and hostTime(date) or now end
  LoginData.serverTime = now
  local supportedRPC = {GetStoryListReq = 1114, OperateStarSoundReq = 1138, OperateSoundPlayListReq = 1139}
  for name, command in pairs(supportedRPC) do eq(Proto.MsgIdByName[name], command, "locked command") end
  -- Precomputed proto3 packed storyList=[70030001], with both preference arrays omitted.
  local rawStory = string.char(10, 4, 177, 165, 178, 33)
  eq(pb.decode("GetStoryListRsp", rawStory).storyList[1], STORY, "independent protobuf bytes")
  if case == "missing-clean" or case == "empty-clean" or case == "missing-story-dirty" or case == "missing-data-dirty" then
    rawStory = pb.encode("GetStoryListRsp", {storyList = {STORY, A}, staredSoundLst = {A}, soundPlaylist = {DEFAULT, B}})
  end
  local archive = {GetStoryListRsp = rawStory}
  local bootArchive = case == "window" or case == "migration" or case == "alias-read" or case == "clean-local"
    or case == "missing-clean" or case == "empty-clean" or case == "missing-story-dirty" or case == "missing-data-dirty"
    or case == "damaged-read"
  if bootArchive then
    -- These three binary bootstrap records contain only the fields Archive needs.
    -- They are research fixtures and carry no archived account data.
    local function field(tag, value) return string.char(tag, #value) .. value end
    local enter = assert(Proto.Schema:match("message EnterGameRsp%s*{(.-)}"))
    local enterActor = assert(tonumber(enter:match("ActorInfo%s+actor%s*=%s*(%d+)")))
    local enterExist = assert(tonumber(enter:match("bool%s+actorExist%s*=%s*(%d+)")))
    local scene = assert(Proto.Schema:match("message SceneInfo%s*{(.-)}"))
    local chapter = assert(tonumber(scene:match("SceneChapter%s+curChapterInfo%s*=%s*(%d+)")))
    archive.EnterGameRsp = string.char(enterExist << 3, 1) .. field((enterActor << 3) | 2, "")
    archive.GetSceneInfoRsp = field(10, field((chapter << 3) | 2, ""))
    archive.GetAllCardsRsp = field(10, "")
  end
  local originalOpen = io.open
  function io.open(path, mode)
    local name = path:match("^/mem/StarfallOffline/archive/(%w+)%.pb$")
    if name then
      local bytes = archive[name]
      return bytes and {read = function() return bytes end, close = noop}
    end
    return originalOpen(path, mode)
  end
  local function profile(story)
    return {
      actor = {uin = UIN, level = 20, openId = "fixture", createStamp = now - 1000},
      items = {{itemUid = ITEM_UID, uin = UIN, itemId = 21000004, count = 10}},
      cardList = {{cardId = 10000101, cardUid = UIN - 1, uin = UIN}},
      sceneInfos = {{sceneType = 1, currentChapter = 50000101}},
      settings = "fixture", plotIdLst = {765}, storyData = story,
      archiveImported = true, archiveExtendedImported = case ~= "migration" and case ~= "clean-local",
    }
  end
  local slot = bootArchive and "archive" or "default"
  local profileModule = require("OfflineProfile")
  local initial = profile(case ~= "window" and {
    storyList = {STORY, A, C}, staredSoundLst = {}, soundPlaylist = {}, extension = {token = "retained"},
  } or nil)
  if case == "migration" or case == "alias-read" or case == "clean-local" then
    initial.storyData.staredSoundLst, initial.storyData.soundPlaylist = {A}, {C, DEFAULT}
    if case == "migration" then initial.storyDirty = true end
    if case == "alias-read" then initial.storyDataDirty = true end
  end
  if case == "missing-clean" then
    initial.archiveExtendedImported = nil
    initial.storyData.storyList = nil
    initial.storyData.soundPlaylist = {C, DEFAULT}
  elseif case == "empty-clean" then
    initial.storyData.storyList = {}
    initial.storyData.staredSoundLst, initial.storyData.soundPlaylist = nil, nil
  elseif case == "missing-story-dirty" or case == "missing-data-dirty" then
    initial.archiveExtendedImported = nil
    initial.storyData.storyList, initial.storyData.staredSoundLst = nil, nil
    initial.storyData.soundPlaylist = {C, DEFAULT}
    if case == "missing-story-dirty" then initial.storyDirty = true else initial.storyDataDirty = true end
  end
  local other = profileModule.new_store("music-other")
  local otherProfile = profile({storyList = {STORY}, staredSoundLst = {B}, soundPlaylist = {C}})
  otherProfile.actor.uin = UIN + 1
  other.save(otherProfile)
  local otherPath = "/mem/StarfallOffline/music-other/profile.json"
  local otherBytes = disk.ReadAllText(otherPath)
  profileModule.new_store(slot).save(initial)
  local offline = require("OfflineBootstrap")
  local store = offline.store
  local path = "/mem/StarfallOffline/" .. slot .. "/profile.json"
  local function snapshot()
    return {disk.ReadAllText(path), disk.ReadAllText(path .. ".bak"), store.revision(), writes, clockCalls, progressCalls}
  end
  local function zero(label, action)
    local old = snapshot()
    local result = action()
    local current = snapshot()
    for index, value in ipairs(old) do eq(current[index], value, label .. " storage/clock snapshot " .. index) end
    return result
  end
  local function send(name, msg, expected, seq)
    Net.Send(name, msg, nil, nil, seq)
    flush()
    local reply = commands[#commands]
    eq(reply.name, name:gsub("Req$", "Rsp"), "matching reply")
    eq(reply.head.retCode, expected, name)
    return reply
  end
  local STAR, LIST, READ = "OperateStarSoundReq", "OperateSoundPlayListReq", "GetStoryListReq"
  local function operate(name, id, op, code, seq)
    return send(name, {soundId = id, opType = op}, code or 0, seq).body
  end
  local function stage(favorites, playlist)
    local saved = store.load()
    saved.storyData.staredSoundLst, saved.storyData.soundPlaylist = favorites, playlist
    store.save(saved)
  end
  local function preserves(label)
    local saved = store.load()
    eq(saved.actor.uin, UIN, label .. " UIN")
    eq(saved.items[1].itemUid, ITEM_UID, label .. " item UID")
    eq(saved.items[1].count, 10, label .. " item count")
    eq(saved.cardList[1].cardUid, UIN - 1, label .. " card UID")
    eq(saved.settings, "fixture", label .. " settings")
    eq(saved.plotIdLst[1], 765, label .. " plot")
    eq(disk.ReadAllText(otherPath), otherBytes, label .. " other slot")
    if case ~= "window" and case ~= "damaged-read" and case ~= "damaged-delivery" and initial.storyData.storyList then
      array(saved.storyData.storyList, initial.storyData.storyList, label .. " story authorization")
      eq(saved.storyData.extension.token, "retained", label .. " other story data")
    end
  end

  local function rejectedSnapshot(request, args, reason, alter)
    local favoriteCache, playlistCache = {B}, {DEFAULT, C}
    MusicPlaybackData.SetFavorites(favoriteCache)
    MusicPlaybackData.SetPlaylist(playlistCache)
    local successCount, failureCount = 0, 0
    local function sendRequest()
      Net.Send(request, args, function() successCount = successCount + 1 end, function(code)
        eq(code, -1000, "rejection reaches original error callback")
        failureCount = failureCount + 1
      end)
    end
    if alter then
      sendRequest()
      alter()
    end
    zero("damaged snapshot refusal", function()
      if not alter then sendRequest() end
      eq(#waiter.waitMsgTable, 1, "request registered the original waiter")
      local count, hidden = #commands, hiddenWaiters
      flush()
      eq(#commands, count + 1, "damaged state returns one protocol reply")
      eq(commands[#commands].head.retCode, -1000, "damaged state has a controlled return code")
      eq(commands[#commands].bytes, "", "damaged state supplies no success body")
      eq(FloatTipsUtil.lastText, reason, "damaged state has a clear refusal reason")
      eq(#waiter.waitMsgTable, 0, "original waiter released")
      eq(hiddenWaiters, hidden + 1, "original waiter hides its waiting layer")
      eq(successCount, 0, "no success callback")
      eq(failureCount, 1, "one error callback")
      eq(MusicPlaybackData.GetFavorites(), favoriteCache, "favorite listener did not overwrite cached preferences")
      eq(MusicPlaybackData.GetPlaylist(), playlistCache, "playlist listener did not overwrite cached preferences")
      eq(ActorData.GetStoryList()[STORY], nil, "actor listener received no purported success")
    end)
  end

  if case == "window" then
    zero("clean archive read", function()
      local read = send(READ, {newStory = DEFAULT}, 0)
      eq(read.bytes, rawStory, "raw archive bytes retained")
      array(MusicPlaybackData.GetFavorites(), {}, "empty favorites through original Service")
      array(MusicPlaybackData.GetPlaylist(), {}, "empty playlist through original Service")
      eq(ActorData.GetStoryList()[DEFAULT], nil, "nonzero read grants no music authorization")
    end)
    local revision, clock = store.revision(), clockCalls
    musicWindow.OnInit({SetViewAsync = function(_, _, _, cb) cb(node()) end})
    take()()
    local request = pb.decode("Msg", offline.lastRequest)
    eq(request.head.cmd, 1139, "original window schedules playlist write")
    local body = pb.decode(LIST, request.body)
    eq(body.soundId, DEFAULT, "original window uses default song")
    eq(body.opType, 1, "original window requests add")
    flush()
    eq(commands[#commands].head.retCode, 0, "original default add succeeds")
    eq(commands[#commands].bytes, string.char(10, 4, 130, 157, 186, 33), "default packed array reply")
    array(MusicPlaybackData.GetPlaylist(), {DEFAULT}, "listener committed window playlist")
    eq(ui.Main.MusicPlayList.TipsList.numItems, 1, "original success callback renders playlist")
    eq(ActorData.GetStoryList()[DEFAULT], nil, "default exception does not grant unlock")
    eq(ActorData.GetStoryList()[STORY], 0, "Actor listener also consumed wire snapshot")
    eq(store.revision(), revision + 1, "one persistent default change")
    eq(clockCalls, clock, "window read and music write skip energy")
    ui.Main.MusicChoiceRegion.MusicInfo.CollectBtn.onClick.click()
    flush()
    array(MusicPlaybackData.GetFavorites(), {DEFAULT}, "original favorite callback")
    eq(ui.Main.MusicChoiceRegion.MusicInfo.CollectBtn.button, 1, "favorite indicator set")
    ui.Main.MusicChoiceRegion.MusicInfo.CollectBtn.onClick.click()
    flush()
    array(MusicPlaybackData.GetFavorites(), {}, "original unfavorite callback with default empty field")
    eq(commands[#commands].bytes, "", "empty success array is omitted in binary protobuf")
    eq(ui.Main.MusicChoiceRegion.MusicInfo.CollectBtn.button, 0, "favorite indicator cleared")
    zero("original last-track button", function()
      local count = #commands
      ui.Main.MusicPlayList.DeleteBtn.onClick.click()
      flush()
      eq(#commands, count, "original manager intercepts request")
      eq(FloatTipsUtil.lastText, T(20656), "original last-track hint")
    end)
    zero("reopen existing list", function() musicWindow.UpdateInfo() flush() end)
    waiter.Destroy()
    MusicPlaybackData.Clear()
    package.loaded.OfflineBootstrap = nil
    setBootSession(offline.transactionSession + 1)
    local restarted = require("OfflineBootstrap")
    eq(restarted.transactionSession, offline.transactionSession + 1, "cold Bootstrap advances session")
    local coldRevision = restarted.store.revision()
    send(READ, {newStory = 0}, 0)
    array(MusicPlaybackData.GetPlaylist(), {DEFAULT}, "cold Bootstrap restores default playlist")
    array(MusicPlaybackData.GetFavorites(), {}, "cold Bootstrap restores empty favorites")
    eq(MusicPlaybackData.GetPlayIndex(), 1, "original process index starts at one")
    eq(restarted.store.revision(), coldRevision, "cold GetStoryList is read only")
  elseif case == "migration" or case == "alias-read" or case == "clean-local" then
    zero("legacy alias read", function()
      local body = send(READ, {newStory = 0}, 0).body
      array(body.storyList, {STORY, A, C}, "legacy storyList survives archive")
      array(body.staredSoundLst, {A}, "legacy favorites survive archive")
      array(body.soundPlaylist, {C, DEFAULT}, "legacy playlist survives archive")
    end)
    operate(LIST, C, 2)
    local saved = profileModule.new_store(slot).load()
    eq(saved.storyDirty, true, "legacy read dirty marker")
    eq(saved.storyDataDirty, true, "archive migration dirty marker")
    array(saved.storyData.soundPlaylist, {DEFAULT}, "legacy mutation persisted")
  elseif case == "missing-clean" then
    zero("legacy partial snapshot", function()
      local reply = send(READ, {newStory = 0}, 0)
      array(reply.body.storyList, {STORY, A}, "missing authorization inherits archive")
      array(reply.body.staredSoundLst, {}, "explicit empty favorites override archive")
      array(reply.body.soundPlaylist, {C, DEFAULT}, "existing playlist overrides archive")
      eq(ActorData.GetStoryList()[STORY], 0, "actor receives restored authorization")
      eq(store.load().storyData.storyList, nil, "read preserved stored missing field")
      eq(store.load().storyData.extension.token, "retained", "migration preserved extension")
    end)
    operate(STAR, A, 1)
    local saved = profileModule.new_store(slot).load()
    array(saved.storyData.storyList, {STORY, A}, "effective authorization survives first preference write")
    array(saved.storyData.staredSoundLst, {A}, "archived authorization can enable first favorite")
    array(saved.storyData.soundPlaylist, {C, DEFAULT}, "other preference survives first write")
    eq(saved.storyData.extension.token, "retained", "first write preserved extension")
  elseif case == "empty-clean" then
    zero("explicit empty authorization", function()
      local reply = send(READ, {newStory = 0}, 0)
      array(reply.body.storyList, {}, "explicit empty authorization overrides archive")
      array(reply.body.staredSoundLst, {A}, "missing favorites inherit archive")
      array(reply.body.soundPlaylist, {DEFAULT, B}, "missing playlist inherits archive")
      eq(ActorData.GetStoryList()[A], nil, "explicit empty set grants no authorization")
      eq(store.load().storyData.staredSoundLst, nil, "query does not persist inherited favorites")
      eq(store.load().storyData.soundPlaylist, nil, "query does not persist inherited playlist")
    end)
  elseif case == "missing-story-dirty" or case == "missing-data-dirty" then
    zero("dirty legacy omissions", function()
      local reply = send(READ, {newStory = 0}, 0)
      array(reply.body.storyList, {}, "dirty missing authorization does not use older archive")
      array(reply.body.staredSoundLst, {}, "dirty missing favorites do not use older archive")
      array(reply.body.soundPlaylist, {C, DEFAULT}, "dirty existing playlist retained")
      eq(store.load().storyData.extension.token, "retained", "dirty extension retained")
    end)
  elseif case == "damaged-read" then
    local function damaged(story, reason, dirty)
      local profile = store.load()
      profile.storyData = story
      profile.storyDataDirty = dirty
      store.save(profile)
      rejectedSnapshot(READ, {newStory = 0}, reason)
    end
    damaged({soundPlaylist = {DEFAULT}, staredSoundLst = true}, "既有音乐列表待核对")
    damaged({soundPlaylist = false, staredSoundLst = {}}, "既有音乐列表待核对", true)
    damaged({staredSoundLst = {[1] = A, [3] = C}}, "既有音乐列表待核对")
    damaged({staredSoundLst = {A, A}}, "既有音乐列表待核对")
    damaged({soundPlaylist = {21000004}, staredSoundLst = {}}, "既有音乐列表待核对")
    damaged({storyList = {STORY, "bad"}, soundPlaylist = {DEFAULT}}, "既有剧情授权待核对")
    damaged({storyList = {[1] = STORY, [3] = A}}, "既有剧情授权待核对")
    damaged(false, "既有音乐存档待核对")
  elseif case == "damaged-delivery" then
    rejectedSnapshot(STAR, {soundId = A, opType = 1}, "既有音乐列表待核对", function()
      local profile = store.load()
      array(profile.storyData.staredSoundLst, {A}, "write committed before later data becomes invalid")
      profile.storyData.staredSoundLst = true
      store.save(profile)
    end)
  elseif case == "interleave" then
    local reads, oldWrites = 0, 0
    ActorService.GetStoryListReq(0, function(reply)
      array(reply.soundPlaylist, {DEFAULT}, "late read response")
      array(MusicPlaybackData.GetPlaylist(), {DEFAULT}, "late read listener")
      eq(ActorData.GetStoryList()[A], 0, "late read actor consumer")
      reads = reads + 1
    end)
    local lateRead = take()
    operate(LIST, DEFAULT, 1)
    zero("late read", lateRead)
    eq(reads, 1, "distinct read waiter actually called")
    MusicPlaybackService.FavoritesOperationReq(A, 1, function(reply)
      array(reply.staredSoundLst, {}, "late old write sees latest")
      eq(reply.staredSoundLst, MusicPlaybackData.GetFavorites(), "listener installed response before callback")
      oldWrites = oldWrites + 1
    end)
    local oldWrite = take()
    operate(STAR, A, 2)
    zero("late write", oldWrite)
    eq(oldWrites, 1, "distinct write waiter actually called")
    array(MusicPlaybackData.GetFavorites(), {}, "latest cache survived late write")
    local receipts, count = store.load().processed_transactions, 0
    for _, receipt in pairs(receipts) do
      if receipt.result.staredSoundLst and #receipt.result.staredSoundLst == 1 then
        array(receipt.result.staredSoundLst, {A}, "original write receipt immutable")
        count = count + 1
      end
    end
    eq(count, 1, "persisted anchor for old successful write")
    stage({}, {DEFAULT, B, C})
    local removed = 0
    MusicPlaybackService.PlaylistOperationReq(C, 2, function(reply)
      array(reply.soundPlaylist, {DEFAULT}, "late playlist write sees latest")
      eq(reply.soundPlaylist, MusicPlaybackData.GetPlaylist(), "playlist listener ran before original callback")
      removed = removed + 1
    end)
    local lateRemoval = take()
    operate(LIST, B, 2)
    zero("late playlist removal", lateRemoval)
    eq(removed, 1, "distinct playlist waiter actually called")
  elseif case == "ordered-removal" then
    -- Synthetic multi-track research fixture. B has no authorization in storyList.
    stage({C, B, DEFAULT, A}, {C, B, DEFAULT, A})
    operate(STAR, B, 2)
    array(MusicPlaybackData.GetFavorites(), {C, DEFAULT, A}, "favorite survivor order")
    send(READ, {newStory = 0}, 0)
    musicWindow.OnInit({SetViewAsync = function(_, _, _, cb) cb(node()) end})
    flush()
    local playlist = ui.Main.MusicPlayList.TipsList
    local row = node()
    playlist.itemRenderer(1, row)
    row.onClick.click()
    ui.Main.MusicPlayList.DeleteBtn.onClick.click()
    flush()
    array(MusicPlaybackData.GetPlaylist(), {C, DEFAULT, A}, "playlist survivor order")
    eq(playlist.numItems, 3, "original delete callback renders survivors")
    local cold = profileModule.new_store(slot)
    array(cold.load().storyData.soundPlaylist, {C, DEFAULT, A}, "cold primary")
    array(cold.load_backup().storyData.soundPlaylist, {C, B, DEFAULT, A}, "previous backup order")
    eq(cold.load().actor.uin, UIN, "cold UIN precision")
  elseif case == "boundaries" then
    stage({A}, {DEFAULT})
    local function rejected(name, id, op, reason)
      operate(name, id, op, -1000)
      eq(FloatTipsUtil.lastText, reason, "local refusal explains the held branch")
      eq(commands[#commands].bytes, "", "failure has empty protocol body and non-success code")
    end
    zero("unsupported and malformed music operations", function()
      rejected(STAR, C, 1, "收藏插入顺序待核对")
      rejected(LIST, A, 1, "播放插入顺序待核对")
      rejected(LIST, DEFAULT, 3, "播放移动规则待核对")
      rejected(LIST, DEFAULT, 4, "播放移动规则待核对")
      rejected(LIST, DEFAULT, 2, "音乐播放列表不可为空")
      rejected(STAR, B, 1, "曲目尚未解锁")
      rejected(STAR, 21000004, 1, "曲目编号无效")
      rejected(STAR, A, 3, "音乐操作参数无效")
      operate(LIST, A, 0, -1000)
      send(STAR, {soundId = A, opType = 2, soundIds = {A, C}}, -1000)
      send(STAR, {soundId = {A, C}, opType = 2}, -1000)
      send(LIST, {soundId = DEFAULT, opType = {2}}, -1000)
      send(LIST, "mixed request", -1000)
      operate(STAR, A + 0.5, 1, -1000)
      operate(STAR, "70160001", 1, -1000)
      operate(STAR, math.huge, 1, -1000)
      operate(STAR, 0x100000000, 1, -1000)
      local count = #commands
      Net.Send(STAR, {soundId = A, opType = 2}, nil, nil, 0x100000000)
      Net.Send(STAR, {soundId = A, opType = 2}, nil, nil, false)
      flush()
      eq(#commands, count, "out-of-range sequence cannot register waiter or emit invalid head")
    end)
    zero("duplicate and non-member operations", function()
      array(operate(STAR, A, 1).staredSoundLst, {A}, "duplicate favorite acknowledgement")
      array(operate(LIST, DEFAULT, 1).soundPlaylist, {DEFAULT}, "duplicate playlist acknowledgement")
      array(operate(STAR, C, 2).staredSoundLst, {A}, "missing favorite acknowledgement")
      array(operate(LIST, C, 2).soundPlaylist, {DEFAULT}, "missing playlist acknowledgement")
    end)
    stage({}, {})
    zero("non-default initial playlist unsupported", function()
      rejected(LIST, A, 1, "列表首曲规则待核对")
    end)
  elseif case == "ambiguous" then
    stage({A, A, C}, {DEFAULT, B, C})
    zero("duplicate saved list is held", function() operate(STAR, A, 2, -1000) end)
    array(store.load().storyData.staredSoundLst, {A, A, C}, "duplicates remain on disk")
    stage({[1] = A, [3] = C}, {DEFAULT, B, C})
    zero("sparse saved list is held", function() operate(LIST, C, 2, -1000) end)
    stage({A}, {DEFAULT, 21000004, C})
    zero("unknown saved track is held", function() operate(LIST, C, 2, -1000) end)
  elseif case == "noop-replay" then
    local seq = 0xffffffff
    zero("old absent favorite", function() operate(STAR, A, 2, 0, seq + 0.0) end)
    operate(STAR, A, 1)
    waiter.Destroy()
    zero("same session old no change", function()
      array(operate(STAR, A, 2, 0, seq).staredSoundLst, {A}, "newest cache on old request")
      eq(commands[#commands].head.sequence, seq, "full uint32 sequence")
    end)
    operate(STAR, A, 2)
    array(MusicPlaybackData.GetFavorites(), {}, "new sequence applies current state")
  elseif case == "receipt" then
    local domain = require("OfflineMusicPreferences")
    local session = offline.transactionSession
    local head = {sequence = 792 + 0.0}
    local add, remove = {soundId = A + 0.0, opType = 1.0}, {soundId = A, opType = 2}
    local star = domain.new(store, offline.archive, session, slot).handlers[STAR]
    local added = star(add, head)
    array(added.staredSoundLst, {A}, "normalized request yields complete receipt")
    added.staredSoundLst[1] = B
    added.staredSoundLst[2] = C
    operate(STAR, A, 2)
    local cold = profileModule.new_store(slot)
    local replay = domain.new(cold, offline.archive, session + 0.0, slot).handlers[STAR]
    zero("cold original receipt", function()
      local receipt = replay(remove, {sequence = 792})
      array(receipt.staredSoundLst, {A}, "original persisted receipt wins with distinct state")
      receipt.staredSoundLst[1] = C
      array(replay(add, head).staredSoundLst, {A}, "returned receipt does not alias store")
      array(cold.load().storyData.staredSoundLst, {}, "original receipt did not reapply")
    end)
    local nextSession = domain.new(cold, offline.archive, session + 1, slot).handlers[STAR]
    array(nextSession(add, head).staredSoundLst, {A}, "same sequence is independent in new session")
    local otherStar = domain.new(other, offline.archive, session, "music-other").handlers[STAR]
    array(otherStar(remove, head).staredSoundLst, {B}, "other slot does not reuse first slot's receipt")
  elseif case == "rollback" then
    local before = snapshot()
    failWrite = true
    operate(STAR, A, 1, -1, 954)
    failWrite = false
    local after = snapshot()
    for _, index in ipairs({1, 2, 3, 5, 6}) do eq(after[index], before[index], "save failure rollback " .. index) end
    eq(profileModule.new_store(slot).load().storyData.staredSoundLst[1], nil, "cold primary has no failed favorite")
    waiter.Destroy()
    operate(STAR, A, 1, 0, 954)
    local cold = profileModule.new_store(slot)
    array(cold.load().storyData.staredSoundLst, {A}, "retry commits")
    array(cold.load_backup().storyData.staredSoundLst, {}, "valid backup was previous state")
    local healthy = disk.ReadAllText(path)
    local revision = store.revision()
    failCopy = true
    operate(STAR, A, 2, -1, 955)
    failCopy = false
    eq(disk.ReadAllText(path .. ".bak"), healthy, "failed primary overwrite kept last valid bytes")
    eq(store.revision(), revision, "failed overwrite restores previous transaction revision")
    local recovered = profileModule.new_store(slot)
    array(recovered.load().storyData.staredSoundLst, {A}, "cold recovery uses valid backup")
    waiter.Destroy()
    operate(STAR, A, 2, 0, 955)
    array(profileModule.new_store(slot).load().storyData.staredSoundLst, {}, "retry after partial overwrite")
  end
  preserves(case)
end
