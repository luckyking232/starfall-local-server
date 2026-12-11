return function(host)
  local eq, panes, flush = host.eq, host.panes, host.flush
  local SHOP, CONFIRM = "Activity2ShopWindow", "ShopTokensTipsWindow"
  local COIN, XP, WHEAT = 21000003, 21010001, 21001002
  local GOLD_GRID, XP_GRID = 70430221, 70430222
  local function open()
    host.settingsPane.children[6].AdaptBtn.onClick:Call()
    return assert(panes[SHOP], "history entry opens the original shop")
  end
  local function shopGrid(group, index)
    local section, row = host.node(), host.node()
    panes[SHOP].Main.ItemList.itemRenderer(group - 1, section)
    section.ItemList.itemRenderer(index - 1, row)
    return row, section.ItemList.numItems
  end
  local function gold() return shopGrid(2, 10) end
  local function experience() return shopGrid(2, 11) end
  local function openConfirm(row)
    row.onClick:Call()
    return assert(panes[CONFIRM]).Main.TokensTips.TokensTipsMain
  end
  local function confirm(row) local view = openConfirm(row) view.Buy.SureBtn.onClick:Call() return view end
  local function remaining(row) return row.Item.ItemBtn.ItemNumber.NumberTxt.text end
  local function at(index) return host.replies[index or #host.replies].body end
  local function close(window) UIMgr:CloseWindow(window or SHOP) end
  local function saveItems(change)
    local profile = host.store.load()
    change(profile)
    host.store.save(profile)
    ActorData.SaveItemData({items = profile.items, syncKey = 0})
  end
  local function addItem(profile, uid, itemId, count, uin, expiry)
    profile.items[#profile.items + 1] = {itemUid = uid, itemId = itemId, count = count,
      uin = uin or profile.actor.uin, expireStamp = expiry or 0}
  end
  local function wheat(count)
    saveItems(function(profile)
      for _, row in ipairs(profile.items) do if row.itemId == WHEAT then row.count = count end end
    end)
  end
  local function setupNormalShop(currency)
    require("ShopService")
    local grid = {gridId = 23010103, goodsId = 23110103, boughtNum = 0, unlocked = true,
      startTime = 0, endTime = 0, unlockTime = 0}
    saveItems(function(profile)
      addItem(profile, 42, 21000201, currency)
      profile.shopList = {{typeId = 1, isOpen = true, goods = {grid}}}
    end)
    ShopData = {GetShopGoodsInfoById = function() return grid end, SaveShopInfo = function() end}
    WinResConfig.ShopWindow = {name = "ShopWindow"}
    WindowMsgEnum.ShopWindow = {REFRESH_NUM = 95}
    return function()
      assert(OpenWindow(CONFIRM, nil, grid.goodsId, {21000201}))
      return panes[CONFIRM].Main.TokensTips.TokensTipsMain.Buy.SureBtn.onClick
    end
  end
  local function refused(action, reason)
    local before, beforePrizes = host.snapshot(), #host.prizes
    action()
    flush()
    host.unchanged(before, reason)
    eq(#host.prizes, beforePrizes, "a refusal cannot display rewards")
    eq(#host.waiter.waitMsgTable, 0, "a refusal releases original waiter")
  end
  local function captured()
    local value = host.pb.decode("Msg", host.offline.lastRequest)
    eq(value.head.cmd, 10803, "the original confirm uses 10803")
    local msg = host.pb.decode("ActivityStageShopBuyReq", value.body)
    for key in pairs(msg) do assert(key == "gridId" or key == "buyCount", "private source escaped into protobuf") end
    return msg, value.head.sequence
  end

  if host.case == "shared-confirmation" then
    local normal = setupNormalShop(100)
    normal():Call()
    close(CONFIRM)
    local lateReady
    host.lifecycle.defer_ready = function(name, ready)
      if name == CONFIRM then lateReady = ready return true end
    end
    open()
    gold().onClick:Call()
    host.lifecycle.defer_ready = nil
    local newConfirm = assert(panes[CONFIRM])
    local prizesBefore = #host.prizes
    host.deliverOne()
    eq(panes[CONFIRM], newConfirm, "old ordinary reply must preserve the first historical confirmation before readiness")
    eq(#host.prizes, prizesBefore + 1, "ordinary listener still shows its legitimately purchased reward")
    eq(host.store.load().shopList[1].goods[1].boughtNum, 1, "ordinary purchase stays committed")
    lateReady()
    newConfirm.Main.TokensTips.TokensTipsMain.Buy.SureBtn.onClick:Call()
    flush()
    eq(host.count(WHEAT), 60, "first historical confirmation can complete after old ordinary callback")
    close()

    normal():Call()
    close(CONFIRM)
    local newerButton = normal()
    local ordinaryConfirm = panes[CONFIRM]
    host.deliverOne()
    eq(panes[CONFIRM], ordinaryConfirm, "old ordinary purchase cannot close a new ordinary confirmation for the same grid")
    newerButton:Call()
    flush()
    assert(not panes[CONFIRM], "the current ordinary callback still closes its own window")
    eq(host.store.load().shopList[1].goods[1].boughtNum, 3, "both genuine ordinary confirms settle separately")

    normal():Call()
    close(CONFIRM)
    open()
    confirm(gold())
    prizesBefore = #host.prizes
    local submitted = panes[CONFIRM]
    host.deliverOne()
    eq(panes[CONFIRM], submitted, "late ordinary reply leaves a submitted historical confirmation in place")
    flush()
    eq(#host.prizes, prizesBefore + 2, "both ordinary and historical listeners show their valid rewards")
    eq(host.count(WHEAT), 20, "submitted historical transaction settles once")
    eq(remaining(gold()), T(438, 98), "both historical buys remain recorded")
    assert(not panes[CONFIRM] and #host.waiter.waitMsgTable == 0, "the live history callback closes and both waiters release")
    close()
    print("HISTORICAL_MARKET_OK " .. host.case)
    return
  end

  if host.case == "install-retry" then
    local module, service = require(SHOP), ActivityDungeonService
    local beforeRequest, beforeInit = host.getUpvalue(service.ActivityStageShopBuyReq, "_ENV"), module.OnInit
    local showBuy = require(CONFIRM).ShowBuyBtn
    require(CONFIRM).ShowBuyBtn = function() end
    host.settingsPane.children[6].AdaptBtn.onClick:Call()
    assert(not panes[SHOP] and module.OnInit == beforeInit, "missing anchor prevents all hook changes")
    assert(host.getUpvalue(service.ActivityStageShopBuyReq, "_ENV") == beforeRequest, "request anchor stayed original")
    require(CONFIRM).ShowBuyBtn = showBuy
    local join, faults = debug.upvaluejoin, 0
    debug.upvaluejoin = function(fn, ...)
      if fn == service.ActivityStageShopBuyRsp then
        faults = faults + 1
        error(faults == 1 and "injected install fault" or "injected undo fault")
      end
      return join(fn, ...)
    end
    host.settingsPane.children[6].AdaptBtn.onClick:Call()
    debug.upvaluejoin = join
    eq(faults, 2, "injected error reached both apply and undo")
    assert(not panes[SHOP] and module.OnInit == beforeInit, "a hook installation fault leaves the original view")
    assert(host.getUpvalue(service.ActivityStageShopBuyReq, "_ENV") == beforeRequest, "undo continues after an undo fault")
  end

  local initial = host.snapshot()
  local shop = open()
  host.unchanged(initial, "opening the historical market")
  eq(debug.getinfo(host.getUpvalue(require(SHOP).UpdateInfo, "updateShop"), "S").source,
    "@Activity2ShopWindow.lua.bytes", "original market bytecode")
  eq(debug.getinfo(require(CONFIRM).InitToken, "S").source, "@ShopTokensTipsWindow.lua.bytes", "original confirmation bytecode")
  eq(debug.getinfo(ActivityDungeonService.ActivityStageShopBuyReq, "S").source,
    "@ActivityDungeonService.lua.bytes", "original service bytecode")
  eq(shop.Main.Time.WordTxt.text, "本地历史模式", "historical header replaces live countdown label")
  eq(shop.Main.AssetsTipsList.assetIds[1], WHEAT, "the original asset bar is bound to wheat")
  eq(shop.Main.ItemList.numItems, 3, "original shop groups")
  local rows = 0
  for group = 1, 3 do local _, size = shopGrid(group, 1) rows = rows + size end
  eq(rows, 18, "all original goods remain visible")

  if host.case == "original-flow" then
    eq(remaining(gold()), T(438, 100), "original unbought limit")
    local view = confirm(gold())
    eq(view.Buy.AllPrice.NumberTxt.text, 40, "actual original confirmation price")
    local msg = captured()
    eq(msg.gridId, GOLD_GRID, "actual original gold grid")
    eq(msg.buyCount, 1, "original default quantity")
    flush()
    eq(host.count(WHEAT), 60, "actual Mini2 wheat was charged")
    local amount, uid = host.count(COIN)
    eq(amount, 5000, "configured gold reward")
    eq(uid, 9007199254741001, "gold uses precise local inventory identity")
    eq(host.prizes[#host.prizes][1].item.uid, uid, "original reward window receives precise UID")
    eq(ActorData.GetItemCount(WHEAT), 60, "original item cache reflects the transaction")
    eq(remaining(gold()), T(438, 99), "original refresh reports remaining stock")
    assert(not panes[CONFIRM], "original response callback closes confirmation")
    confirm(experience())
    flush()
    eq(host.count(WHEAT), 20, "a second confirmation charges independently")
    eq(host.count(XP), 4000, "second configured reward")
    eq(at().boughtItem[GOLD_GRID], 1, "response contains all previously bought grids")
    eq(at().boughtItem[XP_GRID], 1, "response also contains the new grid")
    close()
    open()
    eq(remaining(gold()), T(438, 99), "reopening restores saved limit")
    eq(remaining(experience()), T(438, 99), "reopening restores the other limit")
  elseif host.case == "adjacent-callbacks" then
    require("ActivityPlotService")
    ActivityReturnService = require("ActivityReturnService")
    local reviewMap, returnMap
    ActivityPlotData = {UpdateShop = function(map) reviewMap = map end}
    ActivityReturnData = {UpdateBoughtItems = function(map) returnMap = map end}
    WinResConfig.ActivityPlotShopWindow = {name = "ActivityPlotShopWindow"}
    WindowMsgEnum.ActivityPlot = {REFRESH_SHOP = 96}
    local realSend = Net.Send
    local caseRoutes = {ActivityReviewShopBuyReq = 110815, ActivityReturnProShopBuyReq = 110823}
    Net.Send = function(name, msg, callback, ...)
      local responseId = caseRoutes[name]
      if not responseId then return realSend(name, msg, callback, ...) end
      local sequence = Net.msgSequence
      Net.msgSequence = sequence + 1
      local responseName = Proto.MsgNameByID[responseId]
      MsgWaiter(responseName, name, function() error("unexpected resend") end, sequence, callback)
      -- Replay successful neighboring replies through original service listeners and callbacks.
      -- Their production requests remain outside the implemented historical market writes.
      local response = {activityId = msg.activityId, rewards = {}, boughtItem = {[msg.gridId] = msg.buyCount}}
      LeanTween.delayedCall(0.001, function()
        local head = {cmd = responseId, sequence = sequence, retCode = 0}
        Net.LuaMsgDispatcher(responseId, host.pb.encode("Msg", {head = head, body = host.pb.encode(responseName, response)}))
      end)
    end
    local function adjacent(branch, followup)
      assert(OpenWindow(CONFIRM, nil, GOLD_GRID, {WHEAT}, {gridId = GOLD_GRID, boughtNum = 0,
        activityId = 70060502, [branch] = true, callback = followup}))
      return panes[CONFIRM].Main.TokensTips.TokensTipsMain.Buy.SureBtn.onClick
    end
    adjacent("plot"):Call()
    close(CONFIRM)
    local historicalConfirm = openConfirm(gold())
    host.deliverOne()
    eq(reviewMap[GOLD_GRID], 1, "original review listener receives its success")
    eq(panes[CONFIRM].Main.TokensTips.TokensTipsMain, historicalConfirm, "old review reply preserves history")
    close(CONFIRM)

    local formerFollowups, newerFollowups = 0, 0
    adjacent("playerReturns", function() formerFollowups = formerFollowups + 1 end):Call()
    close(CONFIRM)
    adjacent("playerReturns", function() newerFollowups = newerFollowups + 1 end)
    local newer = panes[CONFIRM]
    host.deliverOne()
    eq(returnMap[GOLD_GRID], 1, "original return listener receives its success")
    eq(panes[CONFIRM], newer, "stale return reply preserves the new same-grid return confirmation")
    eq(formerFollowups, 1, "stale return reply still runs its own original follow-up")
    eq(newerFollowups, 0, "stale return reply cannot claim follow-up data from a newer window")
    close(CONFIRM)

    adjacent("playerReturns", function() formerFollowups = formerFollowups + 1 end):Call()
    local originalClose, opened = UIMgr.CloseWindow
    UIMgr.CloseWindow = function(self, window, ...)
      originalClose(self, window, ...)
      if window == CONFIRM and not opened then
        adjacent("playerReturns", function() newerFollowups = newerFollowups + 1 end)
        opened = panes[CONFIRM]
      end
    end
    host.deliverOne()
    UIMgr.CloseWindow, Net.Send = originalClose, realSend
    eq(panes[CONFIRM], assert(opened), "a success can close its own window and reenter the next confirmation")
    eq(formerFollowups, 2, "reentrant close still completes the submitting view's return follow-up")
    eq(newerFollowups, 0, "reentrant close cannot substitute new return callback data")
    eq(#host.waiter.waitMsgTable, 0, "adjacent confirmations release the original waiters")
  elseif host.case == "lifecycle" then
    local delayed, lateReady, lateShopReady
    host.lifecycle.defer_init = function(name, callback)
      if name == CONFIRM then delayed = callback return true end
    end
    gold().onClick:Call()
    close(CONFIRM)
    host.lifecycle.defer_init = nil
    local current = openConfirm(gold())
    delayed()
    current.Buy.SureBtn.onClick:Call()
    local oldClick = current.Buy.SureBtn.onClick.click
    close(CONFIRM)
    local newer = openConfirm(gold())
    oldClick()
    newer.Buy.SureBtn.onClick:Call()
    flush()
    eq(host.count(WHEAT), 20, "stale same-grid callback cannot buy again")
    eq(host.count(COIN), 10000, "two genuine confirmations credit two buys")
    eq(remaining(gold()), T(438, 98), "only genuine purchases count")
    eq(#host.waiter.waitMsgTable, 0, "stale delivery releases waiter")
    host.lifecycle.defer_ready = function(name, callback)
      if name == CONFIRM then lateReady = callback return true end
    end
    gold().onClick:Call()
    close(CONFIRM)
    host.lifecycle.defer_ready = nil
    local latest = openConfirm(experience())
    lateReady()
    eq(latest.Buy.AllPrice.NumberTxt.text, 40, "late SetViewAsync cannot replace current confirmation controls")
    close(CONFIRM)
    close()
    host.lifecycle.defer_ready = function(name, callback)
      if name == SHOP then lateShopReady = callback return true end
    end
    open()
    close()
    host.lifecycle.defer_ready = nil
    local newest = open()
    lateShopReady()
    eq(newest.Main.ItemList.numItems, 3, "late shop readiness cannot replace latest list")
    eq(remaining(gold()), T(438, 98), "new view still renders its own latest purchases")
  elseif host.case == "boundaries" then
    local function request(grid, amount, sequence)
      Net.Send("ActivityStageShopBuyReq", {gridId = grid, buyCount = amount}, nil, nil, sequence)
    end
    refused(function() request(GOLD_GRID, 1) end, "direct same-ID activity traffic lacks history authority")
    refused(function() request(GOLD_GRID, 1, 0x100000000) end, "invalid original sequence")
    refused(function() request(GOLD_GRID, false) end, "non-int32 purchase cannot enter the protobuf encoder")
    for index = 1, 3 do
      refused(function() confirm(shopGrid(3, index)) end, "infinite grid has no evidenced counter contract")
      close(CONFIRM)
    end
    assert(table.concat(host.notices, "\n"):find("不限量商品的购买次数", 1, true))
    wheat(400)
    for index, name in ipairs({"头像框", "背景道具", "曲目"}) do
      refused(function() confirm(shopGrid(2, index)) end, name .. " entitlement deferred")
      assert(table.concat(host.notices, "\n"):find(name .. "解锁", 1, true))
      close(CONFIRM)
    end
    local shopGridData = TableData.GetConfig(GOLD_GRID, "BaseActivityShopGrid")
    shopGridData.activity_shop_id = 70420001
    local domains = require("OfflineHistoricalMarket")
    local domain = domains.new(host.store, host.offline.transactionSession, "default", function() return host.now end)
    local scope = {stage = domain.config(), info = {baseInfo = {activityId = 70060502}}}
    local function settle(grid, amount, sequence)
      return domain.handlers.ActivityStageShopBuyReq({gridId = grid, buyCount = amount}, {sequence = sequence},
        {domain = domain, scope = scope, gridId = grid, buyCount = amount})
    end
    local before = host.snapshot()
    assert(settle(GOLD_GRID, 1, 800)._offlineDisabledReason:find("不属于", 1, true))
    shopGridData.activity_shop_id = 70420002
    scope.info.baseInfo.activityId = 70060501
    assert(settle(GOLD_GRID, 1, 800)._offlineDisabledReason:find("归属", 1, true))
    scope.info.baseInfo.activityId = 70060502
    assert(settle(GOLD_GRID, 0x80000000, 800)._offlineDisabledReason:find("数量", 1, true))
    assert(settle(GOLD_GRID, 1, -1)._offlineDisabledReason:find("序号", 1, true))
    assert(settle(GOLD_GRID, 101, 800)._offlineDisabledReason:find("限购", 1, true))
    assert(settle(GOLD_GRID, 100, 800)._offlineDisabledReason:find("不足", 1, true))
    local price, item = shopGridData.sell_price[1], shopGridData.item[1]
    shopGridData.sell_price[1] = "1:21001001:40"
    assert(settle(GOLD_GRID, 1, 800)._offlineDisabledReason:find("价格", 1, true))
    shopGridData.sell_price[1], shopGridData.item[1] = price, "1:21000003:2147483647"
    assert(settle(GOLD_GRID, 2, 800)._offlineDisabledReason:find("数量范围", 1, true))
    shopGridData.item[1] = item
    host.unchanged(before, "domain validates period, price/limits, uint32 and stock before committing")
    saveItems(function(p)
      addItem(p, 20, WHEAT, 4000, 123123123)
      addItem(p, 21, WHEAT, 4000, p.actor.uin, host.now - 1)
    end)
    assert(settle(GOLD_GRID, 100, 800)._offlineDisabledReason:find("不足", 1, true))
    saveItems(function(p) addItem(p, 22, WHEAT, 1) end)
    assert(settle(GOLD_GRID, 1, 800)._offlineDisabledReason:find("多堆", 1, true))
    saveItems(function(p) p.items[#p.items].expireStamp = host.now + 1 end)
    assert(settle(GOLD_GRID, 1, 800)._offlineDisabledReason:find("限期", 1, true))
    saveItems(function(p) table.remove(p.items) addItem(p, 23, COIN, math.maxinteger) end)
    refused(function() confirm(gold()) end, "award overflow rolls back the entire request")
    close(CONFIRM)
    saveItems(function(p) table.remove(p.items) end)
    local write = host.disk.File.WriteAllText
    host.disk.File.WriteAllText = function(path, bytes)
      if path == host.profilePath .. ".tmp" then error("injected atomic market write failure") end
      return write(path, bytes)
    end
    refused(function() confirm(gold()) end, "atomic write failure leaves primary and backup intact")
    host.disk.File.WriteAllText = write
    close(CONFIRM)
    confirm(gold())
    flush()
    eq(host.count(WHEAT), 360, "retry after disk recovery charges only the eligible wheat stack")
    eq(host.count(COIN), 5000, "disk recovery grants exactly one reward")
    for _, row in ipairs(host.store.load().items) do
      if row.itemUid == 20 or row.itemUid == 21 then eq(row.count, 4000, "foreign and expired stacks stay intact") end
    end
  elseif host.case == "catalogue" then
    wheat(10000) -- Fixture for exhaustively checking prices and limits. Original-flow uses only earned wheat.
    local expected = {
      {1, 1, 70430201, 1000, 21100004, 1}, {1, 2, 70430202, 1000, 21100001, 1},
      {1, 3, 70430203, 400, 21000002, 1}, {2, 4, 70430215, 40, 21090009, 1},
      {2, 5, 70430216, 100, 21040003, 1}, {2, 6, 70430217, 150, 21020014, 1},
      {2, 7, 70430218, 100, 21020007, 1}, {2, 8, 70430219, 50, 21020002, 1},
      {2, 9, 70430220, 50, 21030201, 1}, {2, 10, GOLD_GRID, 40, COIN, 5000},
      {2, 11, XP_GRID, 40, XP, 4000}, {2, 12, 70430223, 40, 21010103, 2},
    }
    local balance = 10000
    for _, expectation in ipairs(expected) do
      local group, index, grid, price, item, award = table.unpack(expectation)
      local view = openConfirm(shopGrid(group, index))
      local count = grid == GOLD_GRID and 2 or 1
      if count > 1 then view.NumberStrip.AddBtn.onClick:Call() end
      eq(view.Buy.AllPrice.NumberTxt.text, price * count, "original total for " .. grid)
      view.Buy.SureBtn.onClick:Call()
      flush()
      balance = balance - price * count
      eq(host.count(WHEAT), balance, "charged exactly the configured wheat for " .. grid)
      eq(host.count(item), award * count, "granted exact permanent reward for " .. grid)
      eq(at().boughtItem[grid], count, "persisted cumulative count for " .. grid)
    end
    for _, expectation in ipairs(expected) do
      local grid = expectation[3]
      eq(at().boughtItem[grid], grid == GOLD_GRID and 2 or 1, "whole table returned for " .. grid)
    end
    local view = openConfirm(gold())
    view.NumberStrip.MaxBtn.onClick:Call()
    eq(view.Buy.AllPrice.NumberTxt.text, 98 * 40, "original quantity selector caps at remaining stock")
    view.Buy.SureBtn.onClick:Call()
    flush()
    eq(at().boughtItem[GOLD_GRID], 100, "maximum confirmed purchase sells out the grid")
    eq(gold().Item.ItemBtn.c2, 1, "original grid controller indicates sold out")
    refused(function() gold().onClick:Call() end, "original sold-out tile cannot reopen confirmation")
    assert(not panes[CONFIRM])
  elseif host.case == "replay" then
    local send, originalMsg, originalSeq = Net.Send
    local reentered = false
    Net.Send = function(name, msg, callback, onError, seq, resend)
      if name == "ActivityStageShopBuyReq" and not reentered then
        reentered = true
        originalMsg, originalSeq = msg, Net.msgSequence
        local result = send(name, msg, callback, onError, seq, resend)
        ActivityDungeonService.ActivityStageShopBuyReq(1, GOLD_GRID)
        return result
      end
      return send(name, msg, callback, onError, seq, resend)
    end
    confirm(gold())
    Net.Send = send
    eq(host.count(WHEAT), 60, "reentrant same request has no authorization")
    local after = host.snapshot()
    Net.Send("ActivityStageShopBuyReq", originalMsg, nil, nil, originalSeq, true)
    host.unchanged(after, "same authorized request and sequence reuses receipt")
    local domain = require("OfflineHistoricalMarket").new(host.store, host.offline.transactionSession,
      "default", function() return host.now end)
    local scope = {stage = domain.config(), info = {baseInfo = {activityId = 70060502}}}
    local function buy(grid, sequence)
      return domain.handlers.ActivityStageShopBuyReq({gridId = grid, buyCount = 1}, {sequence = sequence},
        {domain = domain, scope = scope, gridId = grid, buyCount = 1})
    end
    local original = buy(GOLD_GRID, originalSeq)
    eq(original.boughtItem[XP_GRID], nil, "receipt represents the original moment")
    local newer, applied = buy(XP_GRID, 900)
    assert(applied and newer.boughtItem[XP_GRID] == 1)
    local later = host.snapshot()
    local numberOfReplies = #host.replies
    flush()
    eq(at(numberOfReplies + 1).boughtItem[XP_GRID], 1, "late first response projects latest whole ledger")
    eq(at(numberOfReplies + 1).rewards[1].item.itemId, COIN, "late receipt keeps originally awarded item")
    eq(buy(GOLD_GRID, originalSeq).boughtItem[XP_GRID], nil, "dispatch never rewrites the stored receipt")
    assert(buy(XP_GRID, originalSeq)._offlineDisabledReason:find("回执归属", 1, true))
    host.unchanged(later, "different purchase cannot reuse another identity and projection never writes")
  elseif host.case == "cold-profile" then
    confirm(gold())
    flush()
    local original = host.snapshot()
    local beforeSession = host.offline.transactionSession
    close()
    local productionOpen = io.open
    local profiles = require("OfflineProfile")
    profiles.new_store("market-other").save({actor = host.store.load().actor})
    local function reboot(slot)
      io.open = function(path, flags)
        if slot and path == "/mem/StarfallOffline/profile-slot.txt" then
          return {read = function() return slot end, close = function() end}
        end
        return productionOpen(path, flags)
      end
      package.loaded[SHOP], package.loaded[CONFIRM], package.loaded.OfflineBootstrap = nil, nil, nil
      host.waiter.Destroy()
      host.bootNet()
      host.offline = require("OfflineBootstrap")
      host.store = host.offline.store
      host.offline.installHistoricalMenu(host.account)
      host.account.UpdateAccount()
      ActorData.SaveItemData({items = host.store.load().items or {}, syncKey = 0})
      open()
    end
    reboot("market-other")
    eq(remaining(gold()), T(438, 100), "different slot starts with a separate market ledger")
    eq(ActorData.GetItemCount(WHEAT), 0, "other slot does not inherit wheat")
    host.unchanged(original, "loading a different slot leaves first slot bytes alone")
    close()
    reboot()
    eq(host.offline.transactionSession, beforeSession + 1, "cold startup has a new transaction session")
    eq(remaining(gold()), T(438, 99), "cold startup reloads historical counts from disk")
    eq(ActorData.GetItemCount(WHEAT), 60, "cold startup reloads settled currency from disk")
    eq(ActorData.GetItemCount(COIN), 5000, "cold startup reloads the reward from disk")
    io.open = productionOpen
  elseif host.case == "install-retry" then
    confirm(gold())
    flush()
    eq(host.count(WHEAT), 60, "original UI remains usable after install recovery")
  elseif host.case == "isolation" then
    host.currentActivity.boughtItem = {[GOLD_GRID] = 18}
    local thirdParty, ordinaryResponse = 0, 0
    Net.AddListener("ActivityStageShopBuyRsp", function() thirdParty = thirdParty + 1 end)
    local sendWindow = UIMgr.SendWindowMessage
    UIMgr.SendWindowMessage = function(self, name, ...)
      if name ~= SHOP then ordinaryResponse = ordinaryResponse + 1 end
      return sendWindow(self, name, ...)
    end
    require("ActivityPlotService")
    ActivityReturnService = require("ActivityReturnService")
    for _, branch in ipairs({{"plot", 10815}, {"playerReturns", 10823}}) do
      OpenWindow(CONFIRM, nil, GOLD_GRID, {WHEAT}, {gridId = GOLD_GRID, boughtNum = 0,
        activityId = 70060502, [branch[1]] = true})
      refused(function() panes[CONFIRM].Main.TokensTips.TokensTipsMain.Buy.SureBtn.onClick:Call() end,
        branch[1] .. " stays on its independent RPC")
      eq(host.pb.decode("Msg", host.offline.lastRequest).head.cmd, branch[2], "correct original request identity")
      eq(host.replies[#host.replies].head.cmd, branch[2] + 100000, "correct independent refusal envelope")
      close(CONFIRM)
    end
    confirm(gold())
    flush()
    eq(thirdParty, 0, "history responses only invoke the original scoped listener")
    eq(ordinaryResponse, 0, "history dispatch never refreshes other activity shops")
    eq(host.currentActivity.boughtItem[GOLD_GRID], 18, "ordinary activity keeps its own bought map")
    local ordinary = host.pb.encode("ActivityStageShopBuyRsp", {rewards = {}, boughtItem = {[GOLD_GRID] = 19}})
    Net.LuaMsgDispatcher(110803, host.pb.encode("Msg", {head = {cmd = 110803, sequence = 800, retCode = 0}, body = ordinary}))
    eq(thirdParty, 1, "ordinary activity responses retain their original listener list")
    eq(host.currentActivity.boughtItem[GOLD_GRID], 19, "ordinary response still updates ordinary data")
    eq(remaining(gold()), T(438, 99), "ordinary refresh never overrides the private activity view")
    close()
    host.currentActivity.baseInfo.endStamp = host.now + 123
    ActivityDungeonData.SaveActivityData(require("OfflineHistoricalMini2").config(), 2)
    assert(OpenWindow(SHOP))
    eq(remaining(gold()), T(438, 81), "ordinary original shop reopens on the ordinary cache")
    eq(panes[SHOP].Main.Time.TimeTxt.text, "123", "ordinary original shop still shows operating countdown")
    close()
    setupNormalShop(15)():Call()
    flush()
    eq(host.pb.decode("Msg", host.offline.lastRequest).head.cmd, 10202, "ordinary common shop keeps 10202")
    eq(host.store.load().shopList[1].goods[1].boughtNum, 1, "ordinary shop keeps its own purchase state")
    eq(host.count(WHEAT), 60, "ordinary purchase never spends activity currency")
    assert(not panes[CONFIRM], "ordinary original purchase callback still closes the common confirmation")
    open()
    local beforePrizes = #host.prizes
    confirm(gold())
    close()
    host.settingsPane.children[4].AdaptBtn.onClick:Call()
    flush()
    assert(panes.Activity2MiniGameMainWindow, "the Mini2 scope can follow a closed market with pending delivery")
    eq(#host.prizes, beforePrizes, "old market delivery does not show its rewards over the new Mini2 scope")
    eq(#host.waiter.waitMsgTable, 0, "stale market and Mini2 responses both release their waiters")
    close("Activity2MiniGameMainWindow")
    open()
    eq(remaining(gold()), T(438, 98), "committed counts survive stale delivery and switching scopes")
  else
    error("unknown market case " .. tostring(host.case))
  end
  print("HISTORICAL_MARKET_OK " .. host.case)
end
