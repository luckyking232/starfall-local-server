return function(root, case, directory, eq)
  local source = root .. "/outputs/game-source-134405/"
  package.path = source .. "?.lua;" .. package.path
  local function noop() end
  local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, entry in pairs(value) do result[key] = copy(entry) end
    return result
  end
  local function setUpvalue(fn, name, value)
    for index = 1, math.huge do
      local key, old = debug.getupvalue(fn, index)
      assert(key, name)
      if key == name then
        debug.setupvalue(fn, index, value)
        return old
      end
    end
  end
  local function event()
    return {Set = function(self, fn) self.click = fn end, Clear = noop}
  end
  local function node()
    return setmetatable({numChildren = 0, ResizeToFit = noop, RefreshVirtualList = noop}, {
      __index = function(self, key)
        local value = key == "GetChild" and function(object, name) return object[name] end
          or key == "onClick" and event() or node()
        if getmetatable(value) then value.parent = self end
        self[key] = value
        return value
      end,
    })
  end

  -- Host envelopes exercise original Lua dispatch and copy/default semantics.
  -- The APK's native pb and FairyGUI userdata are outside this fixture.
  local bodies, commands = {}, {}
  local pb = {option = noop}
  function pb.encode(name, value)
    local encoded = copy(value)
    if name == "GetAllCardsRsp" then
      for _, card in ipairs(encoded.cardList) do
        if card.focus == nil then card.focus = false end
        if card.handBookReward == nil then card.handBookReward = false end
      end
    elseif name == "GetCardClickedStoryEventsRsp" then
      for _, row in ipairs(encoded.infos) do row.uin = row.uin or 0 end
    end
    local token = tostring(#bodies + 1)
    bodies[#bodies + 1] = {name = name, value = encoded}
    return token
  end
  function pb.decode(name, token)
    local body = assert(bodies[tonumber(token)], name)
    eq(body.name, name, "envelope carries expected schema")
    return copy(body.value)
  end

  package.loaded.pb = pb
  package.loaded.Protoc = {load = function() return true end}
  package.loaded.ErrorCode = {DealError = noop}
  package.loaded.Proto = dofile(source .. "Proto.lua")
  package.preload.MsgWaiter = nil
  for _, name in ipairs({"OfflineProfile", "OfflineArchive", "OfflineEnergy"}) do package.preload[name] = nil end
  package.loaded.Card_CardListWindowByName = true
  package.loaded.Story_StoryWindowByName = true
  package.loaded.Story_CardStarWindowByName = true
  Json = require("Json")
  TableData = require("TableData")
  local hostCS, hostPrint = CS, print
  CS = nil
  dofile(source .. "Util.lua")
  CS, print = hostCS, hostPrint
  Language = {wordConfigName = "BaseWord_cn"}
  t_sort = table.sort
  PrintTable, printWarning, printError = noop, noop, noop
  COMMON_ITEM_ID = {ENERGY = 21000004}
  ProtoEnum.ATTR_ID = {ATK = 40000103, DEF = 40000104, MAX_HP = 40000102, HP = 40000101}
  RED_DOT_DATA_TYPE = {CARD = "card", STORY = "story"}
  WinResConfig = {NetCheckWindow = {name = "waiting"}, CardListWindow = {name = "members"},
    CardDetailsWindow = {name = "member detail"}, StoryCardStarWindow = {name = "handbook"}}
  HEAD_ICON_TYPE_ENUM = {RECT = 1, BANNER = 2}
  FEATURE_ENUM = {CARD_LIST = 1}
  UILayer = {NetCheck = 1}
  OpenWindow = noop
  ActorMgr.ShowUin = noop
  UIMgr.HideWindow = noop
  UIMgr.IsWindowOpen = function(_, name) return case == "focus" and name == "members" end
  UIUtil.SetText, UIUtil.ShowStarList, UIUtil.SetHeadByFaceId, UIUtil.SetEffectToUI = noop, noop, noop, noop
  UIUtil.ShowCardTips = function(_, card, click) card.onClick:Set(click) end
  ChangeUIController = function(item, name, value) item[name or "main"] = value end
  LevelIsWithTheRange = function() return false end
  CurrencyReturnWindow = {SetCurrencyReturn = noop}
  RedDotMgr.AddNode = noop
  local redDot = {}
  function RedDotMgr.UpdateNode(kind) redDot[kind] = (redDot[kind] or 0) + 1 end
  local itemBroadcasts, popups = 0, {}
  function UIMgr:SendBroadcastMessage(message)
    if message == "item-change" then itemBroadcasts = itemBroadcasts + 1 end
  end
  GetItemTips = {Show = function(rewards) popups[#popups + 1] = rewards end}
  CS.LuaSocketManager = {Singleton = {InitLua = noop, Send = function() error("unexpected native socket") end}}
  Application = CS.UnityEngine.Application
  CS.System = {IO = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(directory)}
  local pending = {}
  function LeanTween.delayedCall(delay, callback) pending[#pending + 1] = {delay = delay, callback = callback} end
  local function take()
    for index, call in ipairs(pending) do
      if call.delay == 0.001 then
        table.remove(pending, index)
        return call.callback
      end
    end
    error("no scheduled response")
  end
  local function flush()
    while #pending > 0 do
      local scheduled = pending
      pending = {}
      table.sort(scheduled, function(a, b) return a.delay < b.delay end)
      for _, call in ipairs(scheduled) do call.callback() end
    end
  end
  Net = dofile(source .. "Net.lua")
  package.loaded.Net = Net
  local dispatch = Net.LuaMsgDispatcher
  Net.LuaMsgDispatcher = function(id, envelope)
    local msg = pb.decode("Msg", envelope)
    commands[#commands + 1] = {name = Proto.MsgNameByID[id], head = msg.head,
      body = pb.decode(Proto.MsgNameByID[id], msg.body)}
    dispatch(id, envelope)
  end
  local waiter = require("MsgWaiter")
  dofile(source .. "ActorData.lua")
  dofile(source .. "CardMgr.lua")
  dofile(source .. "CardService.lua")
  dofile(source .. "RedDot_Card.lua")
  dofile(source .. "RedDot_Story.lua")
  CardService.Init()
  Net.AddListener(Proto.MsgName.GetAllCardsRsp, ActorService.DealGetAllCardsRsp)
  Net.AddListener(Proto.MsgName.GetItemsRsp, ActorService.DealGetItemsRsp)
  local collectionWindow = require("CardListWindow")
  local storyWindow = require("StoryWindow")
  local growWindow = require("StoryCardStarWindow")

  local now = 1700000000
  local hostTime = os.time
  os.time = function(date) return date and hostTime(date) or now end
  LoginData.serverTime = now
  local uin, cardA, cardB = 9007199254740993, 10000101, 10000102
  local uidA, uidB, itemUid = 9007199254741093, 9007199254741094, 9007199254741193
  local fashionA = TableData.GetConfig(cardA, "BaseCard").fashion_id
  local fashionB = TableData.GetConfig(cardB, "BaseCard").fashion_id
  local function card(id, uid, fashion, grade, claimed)
    return {cardId = id, cardUid = uid, uin = uin, level = 10, quality = 1, grade = grade, power = uid == uidA and 7 or 9,
      attributes = {[40000103] = 101}, handBookReward = claimed, fashionId = fashion,
      ownFashionIds = {[fashion] = now - 60}}
  end
  local function buildProfile()
    return {
      actor = {uin = uin, openId = "fixture", name = "Original", level = 20, faceId = 3,
        activeHandBookGrowId = 0, createStamp = now - 1000, attrItemIds = {333}, showFashionIds = {fashionA}},
      items = {{itemUid = 1, itemId = 21000004, uin = uin, count = 10},
        {itemUid = itemUid, itemId = 21000001, count = 23, uin = uin}},
      itemSyncKey = 32, cardSyncKey = 18, nextItemUid = itemUid,
      cardList = {card(cardA, uidA, fashionA, 3), card(cardB, uidB, fashionB, 4, true)},
      storyData = {eventIds = {888}},
      sceneInfos = {{sceneType = 1, currentChapter = 50000101}},
      archiveImported = true, archiveExtendedImported = true,
    }
  end
  local slot = case == "migration" and "archive" or "default"
  local archiveBodies
  if case == "migration" then
    archiveBodies = {
      EnterGameRsp = pb.encode("EnterGameRsp", {actorExist = true, actor = buildProfile().actor}),
      GetAllCardsRsp = pb.encode("GetAllCardsRsp", {cardList = buildProfile().cardList}),
      GetSceneInfoRsp = pb.encode("GetSceneInfoRsp", {sceneInfos = {{curChapterInfo = {chapterId = 50000101}}}}),
      GetCardClickedStoryEventsRsp = pb.encode("GetCardClickedStoryEventsRsp",
        {infos = {{cardId = cardB, uin = uin, eventIds = {fashionB}}}}),
    }
    local open = io.open
    function io.open(path, mode)
      local name = path:match("^/mem/StarfallOffline/archive/(%w+)%.pb$")
      if name and mode == "rb" then
        local body = archiveBodies[name]
        if body then return {read = function() return body end, close = noop} end
        return nil
      end
      return open(path, mode)
    end
  end
  local profileModule = require("OfflineProfile")
  local seed = profileModule.new_store(slot)
  local initial = buildProfile()
  if case == "migration" then
    initial.archiveExtendedImported = nil
    initial.storyEventsDirty = true
    initial.infos = {{cardId = cardA, uin = uin, eventIds = {fashionA}}}
  end
  seed.save(initial)
  local offline = require("OfflineBootstrap")
  local store = offline.store
  local function readCache()
    local profile = store.load()
    ActorData.SaveActorData(profile.actor)
    ActorData.SaveItemData({items = profile.items, syncKey = profile.itemSyncKey})
    ActorData.SaveCardData(pb.decode("GetAllCardsRsp", pb.encode("GetAllCardsRsp",
      {cardList = profile.cardList, syncKey = profile.cardSyncKey})))
  end
  readCache()
  local disk = CS.System.IO.File
  local path = "/mem/StarfallOffline/" .. slot .. "/profile.json"
  local function diskState()
    return disk.ReadAllText(path), disk.ReadAllText(path .. ".bak"), store.revision()
  end
  local function zeroWrite(label, action)
    local primary, backup, revision = diskState()
    action()
    eq(disk.ReadAllText(path), primary, label .. " primary bytes")
    eq(disk.ReadAllText(path .. ".bak"), backup, label .. " backup bytes")
    eq(store.revision(), revision, label .. " revision")
  end
  local function send(name, msg, expected, sequence)
    Net.Send(name, msg, nil, nil, sequence)
    flush()
    local response = commands[#commands]
    eq(response.name, name:gsub("Req$", "Rsp"), "original reply name")
    eq(response.head.retCode, expected, name)
    return response.body
  end
  local function settleDaySetup()
    local profile = store.load()
    profile.energyRecoverDay = require("OfflineTime").day_key(now - 86400)
    profile.energyRecover = 3
    profile.energyState.nextRecoverStamp = now - 1
    store.save(profile)
  end

  if case == "growth" then
    local a, b = 24040101, 24040102
    local calls = 0
    local firstSequence = Net.msgSequence
    CardService.ActivateHandBookGrowReq(a, function(reply)
      eq(ActorData.GetActorInfo().activeHandBookGrowId, b, "global ActorInfo listener runs before callback")
      eq(reply.info.faceId, 7, "full current actor comes through the original response")
      calls = calls + 1
    end)
    local old = take()
    local profile = store.load()
    eq(profile.actor.activeHandBookGrowId, a, "first configured node committed")
    eq(profile.cardList[1].power, 7, "power cannot absorb the handbook bonus")
    eq(profile.cardList[1].attributes[40000103], 101, "card's base attack stays separate")
    profile.actor.name, profile.actor.faceId = "Updated", 7
    store.save(profile)
    send("ActivateHandBookGrowReq", {handBookGrowId = b}, 0)
    old()
    eq(calls, 1, "different waiter consumes delayed first response")
    eq(ActorData.GetActorInfo().name, "Updated", "old ActorInfo cannot roll back a name")
    eq(ActorData.GetActorInfo().showFashionIds[1], fashionA, "ActorInfo replacement keeps account showcase")
    local replay = store.load().processed_transactions
    local receipt
    for key, value in pairs(replay) do
      if key:match(":ActivateHandBookGrowReq:%d+:" .. firstSequence .. "$") then receipt = value.result end
    end
    eq(receipt.info.activeHandBookGrowId, a, "historical reply kept")
    eq(receipt.info.name, "Original", "historical actor fields kept")
    local collection = require("OfflineCardCollection")
    local replayHandler = collection.new(profileModule.new_store(slot), offline.transactionSession)
      .handlers.ActivateHandBookGrowReq
    local detached = replayHandler({}, {sequence = firstSequence})
    detached.info.name = "changed by caller"
    eq(replayHandler({}, {sequence = firstSequence}).info.name, "Original", "returned receipts are detached")
    local alternate = profileModule.new_store("alternate")
    local alternateProfile = buildProfile()
    alternateProfile.actor.name = "Separate slot"
    alternate.save(alternateProfile)
    local other = collection.new(alternate, offline.transactionSession).handlers.ActivateHandBookGrowReq
    eq(other({handBookGrowId = a}, {sequence = firstSequence}).info.name, "Separate slot", "new slot can settle the same key")
    eq(alternate.load().actor.activeHandBookGrowId, a, "new slot has its own revision and state")
    local newSession = collection.new(store, offline.transactionSession + 1).handlers.ActivateHandBookGrowReq
    eq(type(newSession({}, {sequence = firstSequence})._offlineDisabledReason), "string",
      "new session does not replay the earlier response")
    settleDaySetup()
    zeroWrite("old grow replay", function()
      send("ActivateHandBookGrowReq", {handBookGrowId = -1}, 0, firstSequence + 0.0)
    end)
    for id = 24040103, 24040105 do send("ActivateHandBookGrowReq", {handBookGrowId = id}, 0) end
    send("ActivateHandBookGrowReq", {handBookGrowId = 24040201}, 0)
    local attrs = CardData.GetAllHandBookAttrList(24040105)
    eq(attrs[40000103], 2, "original cumulative attack")
    eq(attrs[40000104], 1, "original cumulative defense")
    eq(attrs[40000102], 24, "original cumulative health")
    local configs = {}
    for _, row in pairs(TableData.GetTable("BaseCardHandBookGrow")) do configs[#configs + 1] = row end
    table.sort(configs, function(l, r) return l.id < r.id end)
    setUpvalue(growWindow.GetAttData, "handBookData", configs)
    local _, cost, group = growWindow.GetAttData(ActorData.GetActorInfo().activeHandBookGrowId)
    eq(cost, 6, "original growth window reads spent stars through the cache")
    eq(growWindow.GetStar(), 7, "original growth window reads owned grades")
    eq(group[1].group, 2, "original window moves to the next group")
    local cardData = store.load().cardList[1]
    cardData.skill2Level = {}
    local baseAttrs = CardData.CalculatorCardAttr(cardData, {})
    local preview = CardData.CalculatorCardAttr(cardData, {handBookGrowId = 24040105})
    for attrId, value in pairs(attrs) do eq(preview[attrId] - baseAttrs[attrId], value, "original preview bonus once") end
    local battleProfile = store.load()
    battleProfile.cardList[1].skill2Level, battleProfile.actor.attrItemIds = {}, {}
    store.save(battleProfile)
    local battleModule = dofile(root .. "/patches/lua/OfflineBattle.lua")
    local prepare = battleModule.new(store).handlers.PrepareBattleReq({
      stageId = 50110102, sceneType = 1, cardUid2Pos = {[uidA] = 1},
    }, {sequence = 77})
    local left = prepare.initData.actorLeft
    eq(left.handBookGrowId, 24040201, "existing battle path receives the persisted growth ID")
    local forBattle = CardData.CalculatorCardAttr(cardData, {handBookGrowId = left.handBookGrowId})
    eq(left.unitList[1].maxHp, forBattle[40000102], "battle uses original maximum HP with the bonus once")
    local view, dot = node(), node()
    view.Center = noop
    GetStory_CardStarWindowUis = function(content) return content end
    growWindow.OnInit({SetViewAsync = function(_, _, _, show) show(view) end})
    view.Main.Tips.DotList.itemRenderer(1, dot)
    dot.Dot4Btn.onClick.click()
    flush()
    eq(ActorData.GetActorInfo().activeHandBookGrowId, 24040202, "original growth button requests the exact next node")
    eq(view.Main.Tips.Info.NumberTxt.text, 7, "original success callback refreshes the spent stars")
    eq(redDot.story, 1, "original growth callback refreshes STORY")
  elseif case == "reward" then
    local item = node()
    local render = setUpvalue(storyWindow.OpenCardMap, "ShowHaveCardInfo", noop)
    setUpvalue(storyWindow.OpenCardMap, "ShowHaveCardInfo", render)
    local cardList = ActorData.GetCardList()
    local oneCard = {cardList[1]}
    render(item, oneCard)
    local listed = node()
    item.CardList.itemRenderer(0, listed)
    eq(listed.c3, 1, "unclaimed original member view")
    eq(cardList[1].handBookReward, false, "missing flag defaults off")
    local sequence = Net.msgSequence
    listed.RewardBtn.onClick.click()
    eq(cardList[1].handBookReward, false, "window still owns the captured list before delivery")
    local cardC = 10000103
    local newCard = card(cardC, uidB + 1, TableData.GetConfig(cardC, "BaseCard").fashion_id, 0, false)
    local changed = store.load()
    table.insert(changed.cardList, newCard)
    store.save(changed)
    ActorData.AddCard(copy(newCard))
    local original = oneCard[1]
    local replacement = copy(original)
    ActorData.AddCard(replacement)
    eq(cardList[1], replacement, "original AddCard replaced A's array slot during the wait")
    flush()
    eq(cardList[1].handBookReward, true, "original success callback marks the captured card")
    eq(original.handBookReward, true, "original renderer's detached row also becomes claimed")
    item.CardList.itemRenderer(0, listed)
    eq(listed.c3, 0, "original renderer hides A's reward button after a same-UID replacement")
    eq(cardList[3].handBookReward, false, "a member acquired after settlement cannot be marked claimed")
    eq(ActorData.GetCardSyncKey(), 18, "ordinary claim does not invent a card sync key")
    eq(ActorData.GetCardList(), cardList, "inventory synchronization preserves actor card-list reference")
    eq(popups[1][1].itemId, 21000001, "original GetItemTips sees reward")
    eq(popups[1][1].count, 20, "only the unclaimed card contributed")
    eq(popups[1][1].uid, itemUid, "stack UID survives exact storage")
    eq(ActorData.GetItemCount(21000001), 43, "inventory consumption reads the credited amount")
    eq(itemBroadcasts, 1, "one existing item-change synchronization")
    eq(redDot.story, 1, "original reward callback refreshes the story red dot")
    eq(RedDotStory.CanCradBookReward(), true, "new member still lights the original handbook reward red dot")
    local saved = profileModule.new_store(slot).load()
    eq(saved.cardList[1].handBookReward, true, "new store reads persisted claim")
    eq(saved.cardList[3].handBookReward, false, "newly acquired card is still eligible")
    eq(saved.items[2].count, 43, "new store reads persisted balance")
    settleDaySetup()
    zeroWrite("historical reward replay", function()
      send("FetchHandBookRewardReq", {}, 0, sequence + 0.0)
    end)
    eq(#popups, 1, "same waiter replay shows no new reward")
    eq(itemBroadcasts, 1, "receipts do not re-emit inventory change")
    send("FetchHandBookRewardReq", {}, 0)
    eq(ActorData.GetItemCount(21000001), 63, "the next claim pays only the newly acquired member")
    local emptySequence = Net.msgSequence
    zeroWrite("no pending rewards", function() send("FetchHandBookRewardReq", {}, -1000) end)
    local later = store.load()
    local cardD = 10000104
    table.insert(later.cardList, card(cardD, uidB + 2, TableData.GetConfig(cardD, "BaseCard").fashion_id, 0, false))
    store.save(later)
    zeroWrite("old empty claim does not claim a newly eligible member", function()
      send("FetchHandBookRewardReq", {}, -1000, emptySequence + 0.0)
    end)
    eq(#popups, 2, "old empty receipt never shows another reward")
    send("FetchHandBookRewardReq", {}, 0)
    eq(ActorData.GetItemCount(21000001), 83, "a new sequence claims the later member")
  elseif case == "reward-uid" then
    settleDaySetup()
    local profile = store.load()
    profile.items[2].itemId, profile.items[2].itemUid = 21000003, math.maxinteger - 1
    profile.nextItemUid = math.maxinteger
    profile.cardList[2].handBookReward = false
    store.save(profile)
    zeroWrite("UID exhaustion rolls back every card and balance", function()
      send("FetchHandBookRewardReq", {}, -1)
    end)
    profile = store.load()
    profile.nextItemUid = math.maxinteger - 2
    store.save(profile)
    local response = send("FetchHandBookRewardReq", {}, 0)
    eq(#response.rewards, 2, "every pending member contributes its configured tuple")
    eq(response.rewards[1].uid, math.maxinteger, "allocation skips the existing high UID exactly")
    eq(response.rewards[2].uid, math.maxinteger, "second member credits the newly allocated stack")
    eq(ActorData.GetItemCount(21000001), 40, "two unclaimed members grant 40 opal")
    eq(profileModule.new_store(slot).load().items[3].itemUid, math.maxinteger, "maximum UID persists exactly")
  elseif case == "focus" then
    local cardList = ActorData.GetCardList()
    local ui, first, second = node(), node(), node()
    local list = node()
    setUpvalue(collectionWindow.RefreshCardItem, "collectMode", true)
    setUpvalue(collectionWindow.RefreshCardItem, "isInitPlayAnim", false)
    setUpvalue(collectionWindow.RefreshCardItem, "cardListData", cardList)
    setUpvalue(collectionWindow.InitBtn, "uis", ui)
    setUpvalue(collectionWindow.InitBtn, "list", list)
    collectionWindow.ShowRedDotCtr = noop
    local firstIndex, secondIndex, refreshes = 0, 1, 0
    function list:RefreshVirtualList()
      refreshes = refreshes + 1
      collectionWindow.RefreshCardItem(firstIndex, first)
      collectionWindow.RefreshCardItem(secondIndex, second)
    end
    collectionWindow.InitBtn()
    setUpvalue(collectionWindow.RefreshCardItem, "collectMode", true)
    CardData.SaveDetailsSortData(cardList)
    collectionWindow.RefreshCardItem(0, first)
    collectionWindow.RefreshCardItem(1, second)
    first.CardTips.onClick.click()
    first.CardTips.onClick.click()
    local firstReply, repeatReply = take(), take()
    eq(cardList[1].focus, false, "no focus broadcast before original take-inversion callback")
    firstReply()
    repeatReply()
    eq(cardList[1].focus, true, "different same-frame waiters do not invert twice")
    eq(first.CardTips.CollectSign.c2, 1, "same frame original star controller")
    eq(refreshes, 0, "successful original callbacks do not need a virtual redraw")
    second.CardTips.onClick.click()
    flush()
    eq(cardList[2].focus, true, "second member is independent")
    first.CardTips.onClick.click()
    local old = take()
    ui.Main.CardTypeChoice.CardCollect.ClearBtn.onClick.click()
    local clear = take()
    CardService.SetCardFocusReq(cardA, true)
    local newer = take()
    newer()
    clear()
    old()
    eq(cardList[1].focus, true, "late unstar and clear cannot undo a newer star")
    eq(cardList[2].focus, false, "clear's other member still converges")
    eq(store.load().actor.showFashionIds[1], fashionA, "focus remains separate from profile display")
    eq(store.load().cardList[1].power, 7, "focus never recalculates power")
    eq(CardData.GetSortCardList(nil, true)[1].cardId, cardA, "original strength sort puts focused card first")
    eq(CardData.GetSortCardListByStar(nil, true)[1].cardId, cardA, "original rarity sort puts focused card first")
    local profile = profileModule.new_store(slot).load()
    eq(profile.cardList[1].focus, true, "focus survives opening the same disk slot")
    eq(profile.cardList[2].focus, false, "clear survives opening the same disk slot")
    first.CardTips.onClick.click()
    flush()
    first.CardTips.onClick.click()
    local afterReuse = take()
    firstIndex, secondIndex = 1, 0
    collectionWindow.RefreshCardItem(firstIndex, first)
    collectionWindow.RefreshCardItem(secondIndex, second)
    eq(tonumber(first.gameObjectName), cardB, "originating widget now displays B")
    local priorRefreshes = refreshes
    local originalController = ChangeUIController
    local wrongPaint = 0
    function ChangeUIController(widget, controller, value)
      if widget == first.CardTips.CollectSign and controller == "c2" and value == 1 then
        wrongPaint = wrongPaint + 1
      end
      originalController(widget, controller, value)
    end
    afterReuse()
    ChangeUIController = originalController
    eq(CardData.GetCardDataById(cardA).focus, true, "A still receives the committed focus")
    eq(CardData.GetCardDataById(cardB).focus, false, "B remains independent")
    eq(first.CardTips.CollectSign.c2, 0, "late A callback cannot light B's reused widget")
    eq(wrongPaint, 0, "no transient rendering of A's focus on B")
    eq(second.CardTips.CollectSign.c2, 1, "A's new widget reflects its committed focus")
    eq(refreshes, priorRefreshes + 1, "widget reuse causes one necessary original redraw")
    firstIndex, secondIndex = 0, 1
    list:RefreshVirtualList()
    first.CardTips.onClick.click()
    local afterClose = take()
    setUpvalue(collectionWindow.RefreshCardItem, "cardListData", nil)
    CardData.ClearDetailsSortData()
    afterClose()
    eq(CardData.GetCardDataById(cardA).focus, false, "late window callback safely converges after closing")
    eq(first.CardTips.CollectSign.c2, 1, "late response does not touch a closed display")
    local priorRows = {cardList[1], cardList[2]}
    CardData.SaveDetailsSortData(priorRows)
    setUpvalue(collectionWindow.RefreshCardItem, "cardListData", priorRows)
    local closedItem = node()
    collectionWindow.RefreshCardItem(0, closedItem)
    closedItem.CardTips.onClick.click()
    local afterReopen = take()
    CardData.ClearDetailsSortData()
    local reopenedRows = {cardList[1], cardList[2]}
    CardData.SaveDetailsSortData(reopenedRows)
    setUpvalue(collectionWindow.RefreshCardItem, "cardListData", reopenedRows)
    list:RefreshVirtualList()
    afterReopen()
    eq(closedItem.CardTips.CollectSign.c2, 0, "old window stays untouched after reopening")
    eq(first.CardTips.CollectSign.c2, 1, "the reopened window shows the current saved focus")
  elseif case == "noop-replay" then
    settleDaySetup()
    local clear, star, unstar = {cardId = 0, focus = false},
      {cardId = cardA, focus = true}, {cardId = cardA, focus = false}
    local clearSequence, sameSequence, eventSequence = 871223, 871224, 871225
    zeroWrite("first empty clear", function() send("SetCardFocusReq", clear, 0, clearSequence) end)
    send("SetCardFocusReq", star, 0)
    zeroWrite("old empty clear cannot remove a later star", function()
      local old = send("SetCardFocusReq", clear, 0, clearSequence + 0.0)
      eq(old.cardId, 0, "old empty clear preserves its response")
      eq(old.focus, false, "old clear retains its focus value")
    end)
    eq(store.load().cardList[1].focus, true, "later star remains in the saved card list")
    eq(CardData.GetCardDataById(cardA).focus, true, "later star remains in the original card cache")
    zeroWrite("first same-value focus", function() send("SetCardFocusReq", star, 0, sameSequence) end)
    send("SetCardFocusReq", unstar, 0)
    zeroWrite("old same-value focus cannot restore a later cancellation", function()
      send("SetCardFocusReq", star, 0, sameSequence + 0.0)
    end)
    zeroWrite("initial empty event report and replay", function()
      send("ClickCardStoryEventReportReq", {infos = {}}, 0, eventSequence)
      send("ClickCardStoryEventReportReq", {infos = {{cardId = cardA, eventIds = {fashionA}}}}, 0, eventSequence + 0.0)
    end)
    local session, sequence = offline.transactionSession, 871226
    local collection = require("OfflineCardCollection").new(store, session)
    local handler = collection.handlers.SetCardFocusReq
    local result = handler(clear, {sequence = sequence})
    result.cardId, result.focus = cardA, true
    eq(handler(clear, {sequence = sequence + 0.0}).cardId, 0, "no-change receipt is detached from its caller")
    local key = "cardCollection:SetCardFocusReq:" .. session .. ":" .. sequence
    store.settle_once(key, function() return {cardId = cardB, focus = true} end)
    zeroWrite("durable receipt takes precedence over the in-session receipt", function()
      local stored = handler(clear, {sequence = sequence})
      eq(stored.cardId, cardB, "read stored historical receipt first")
      eq(stored.focus, true, "read historical response value")
    end)
  elseif case == "events" then
    CardMgr.SaveClickedId({})
    collectionWindow.ItemOnClick(cardA)
    flush()
    eq(CardMgr.CheckClicked(cardA, fashionA), true, "single original card click marks the default fashion")
    local sequence = commands[#commands].head.sequence
    zeroWrite("read-set replay", function()
      send("ClickCardStoryEventReportReq", {infos = {}}, 0, sequence)
    end)
    collectionWindow.OnHide()
    flush()
    eq(CardMgr.CheckClicked(cardB, fashionB), true, "original bulk hide callback marks an integer, not a list")
    eq(not RedDotCard.CanCardNew(cardB), true, "original red dot lookup is already clear")
    eq(redDot.card, 2, "original callbacks update the CARD red dot")
    local saved = profileModule.new_store(slot).load()
    eq(#saved.infos, 2, "read sets survive reopening")
    eq(saved.infos[2].eventIds[1], fashionB, "stored event is a scalar")
    eq(saved.infos[2].uin, uin, "omitted UIN preserves exact owner")
    eq(saved.storyData.eventIds[1], 888, "separate plot state preserved")
    CardService.GetCardClickedStoryEventsReq()
    local read = take()
    CardMgr.SaveEventNewReq({cardA}, {85010001}, true)
    local write = take()
    write()
    read()
    eq(CardMgr.CheckClicked(cardB, fashionB), true, "original read listener restores integer events")
    eq(CardMgr.CheckClicked(cardA, 85010001), true, "delayed read includes a newer committed click")
    zeroWrite("original scalar/array check may resend", function()
      collectionWindow.ItemOnClick(cardA)
      flush()
      eq(commands[#commands].name, "ClickCardStoryEventReportRsp", "actual original duplicate reaches domain")
    end)
    zeroWrite("full repeated report", function()
      send("ClickCardStoryEventReportReq", {infos = {
        {cardId = cardA, uin = tostring(uin), eventIds = {fashionA, fashionA}},
        {cardId = cardB, uin = 0, eventIds = {fashionB}},
      }}, 0)
    end)
  elseif case == "event-config" then
    local alternativeFashion = 12001012
    local function report(ids, expected)
      return send("ClickCardStoryEventReportReq", {infos = {{cardId = cardA, eventIds = ids}}}, expected)
    end
    settleDaySetup()
    zeroWrite("unowned preview, locked story, wrong card voice or unreached grade", function()
      report({fashionA, alternativeFashion}, -1000)
      report({fashionA, 85010003}, -1000)
      report({fashionA, 85041021}, -1000)
      report({fashionA, 85051014}, -1000)
      report({fashionA, 85021011}, -1000)
    end)
    local profile = store.load()
    profile.infos = {{cardId = cardA, uin = tostring(uin), eventIds = {fashionA}}}
    profile.cardList[1].ownFashionIds[alternativeFashion] = now
    store.save(profile)
    report({alternativeFashion, 85010002, 85041011, 85051013, alternativeFashion}, 0)
    local saved = profileModule.new_store(slot).load()
    eq(#saved.infos, 1, "entries are merged by card")
    eq(#saved.infos[1].eventIds, 5, "default history and four new reachable events occur once")
    eq(saved.infos[1].uin, tostring(uin), "historical representation of owner stays intact")
    eq(saved.infos[1].eventIds[1], fashionA, "first historical event retained")
    eq(saved.infos[1].eventIds[5], 85051013, "new collection keeps the input event order")
    local soundCard, gatedFashion, sound = 10000202, 12002023, 85032023
    local soundDefault = TableData.GetConfig(soundCard, "BaseCard").fashion_id
    table.insert(saved.cardList, card(soundCard, uidB + 1, soundDefault, 0, true))
    store.save(saved)
    local gated = {infos = {{cardId = soundCard, eventIds = {sound}}}}
    zeroWrite("voice remains locked before global fashion ownership", function()
      send("ClickCardStoryEventReportReq", gated, -1000)
    end)
    saved = store.load()
    saved.ownFashions = {[gatedFashion] = now}
    store.save(saved)
    send("ClickCardStoryEventReportReq", gated, 0)
    eq(store.load().infos[2].eventIds[1], sound, "the original voice fashion gate is accepted")
  elseif case == "migration" then
    eq(store.load().infos[1].cardId, cardA, "extended archive import must respect a dirty read set")
    local alternate = profileModule.new_store("alternate")
    local imported = store.load()
    imported.storyEventsDirty = nil
    imported.infosDirty = true
    store.save(imported)
    assert(alternate.import_text(store.export_text()))
    eq(alternate.load().infos[1].uin, uin, "alternate slot import preserves exact owner")
    CardService.GetCardClickedStoryEventsReq()
    flush()
    eq(CardMgr.CheckClicked(cardA, fashionA), true, "legacy infosDirty read path uses local state")
    eq(CardMgr.CheckClicked(cardB, fashionB), nil, "legacy dirty cache excludes old raw reply")
  elseif case == "boundaries" then
    settleDaySetup()
    zeroWrite("deferred growth", function() send("ActivateHandBookGrowReq", {}, -1000) end)
    zeroWrite("skipped node", function() send("ActivateHandBookGrowReq", {handBookGrowId = 24040102}, -1000) end)
    zeroWrite("already clear", function() send("SetCardFocusReq", {cardId = 0, focus = false}, 0) end)
    zeroWrite("invalid focus requests", function()
      send("SetCardFocusReq", {cardId = 0, focus = true}, -1000)
      send("SetCardFocusReq", {cardId = cardA, focus = 1}, -1000)
      send("SetCardFocusReq", {cardId = 10000227, focus = true}, -1000)
      send("SetCardFocusReq", {cardId = cardA, focus = true}, -1, 4294967296)
    end)
    zeroWrite("outer UIN and malformed batches", function()
      for _, owner in ipairs({9007199254740992, 9007199254740992.0, "9007199254740992", "9223372036854775808"}) do
        send("ClickCardStoryEventReportReq", {infos = {
          {cardId = cardA, eventIds = {fashionA}}, {cardId = cardB, uin = owner, eventIds = {fashionB}},
        }}, -1000)
      end
      send("ClickCardStoryEventReportReq", {infos = {{cardId = cardA, eventIds = {{fashionA}}}}}, -1000)
      send("ClickCardStoryEventReportReq", {infos = {[2] = {cardId = cardA, eventIds = {fashionA}}}}, -1000)
      send("ClickCardStoryEventReportReq", {infos = {
        {cardId = cardA, eventIds = {fashionA}}, {cardId = cardB, eventIds = {fashionA}},
      }}, -1000)
      send("ClickCardStoryEventReportReq", {infos = {}}, 0)
    end)
    local profile = store.load()
    profile.cardList[1].grade, profile.cardList[2].grade = 0, 0
    table.insert(profile.cardList, card(10000199, uidB + 1, 0, 0))
    store.save(profile)
    zeroWrite("hidden mixed rewards and no stars", function()
      send("FetchHandBookRewardReq", {}, -1000)
      send("ActivateHandBookGrowReq", {handBookGrowId = 24040101}, -1000)
    end)
    profile = store.load()
    profile.actor.activeHandBookGrowId = 24050005
    store.save(profile)
    zeroWrite("terminal growth or attempted rollback", function()
      send("ActivateHandBookGrowReq", {handBookGrowId = 24050005}, -1000)
      send("ActivateHandBookGrowReq", {handBookGrowId = 24050004}, -1000)
    end)
    eq(#popups, 0, "no fabricated reward popup")
    local revision = store.revision()
    offline.energy.sync_time()
    eq(store.revision(), revision + 1, "control confirms pending recovery and day rollover could write")
  end
  print("OFFLINE_CARD_COLLECTION_OK " .. case)
end
