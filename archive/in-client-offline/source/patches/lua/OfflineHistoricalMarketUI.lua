local bridge = require("OfflineHistoricalMiniGameUI")
local upvalue, bindUpvalue, override = bridge.upvalue, bridge.bind_upvalue, bridge.override_environment
local M = {}
local SHOP, CONFIRM = "Activity2ShopWindow", "ShopTokensTipsWindow"
local BUY, BOUGHT = "ActivityStageShopBuyReq", "ActivityStageShopBuyRsp"
local HISTORY_LABEL = "本地历史模式"
-- The original renderer subtracts the server clock before formatting. This marker
-- represents a historical view with no operating timestamp, including after subtraction.
local noDeadline = setmetatable({}, {__sub = function(value) return value end})

local function ownedView(init, original, current, onReady)
  local delivered = false
  return init(setmetatable({SetViewAsync = function(_, package, name, ready)
    return original:SetViewAsync(package, name, function(...)
      if delivered or not current() then return end
      delivered = true
      onReady()
      return ready(...)
    end)
  end}, {__index = original}))
end

function M.new(market, net, runtime)
  local ui = {title = "丰收市集"}
  local mode, shopView, confirmView, opening, issuing, listener, installed, installedConfirmation, marketRequest
  local configName = function() return WinResConfig[SHOP].name end
  local confirmName = function() return WinResConfig[CONFIRM].name end
  local requests = setmetatable({}, {__mode = "k"})
  local shopOpenings = setmetatable({}, {__mode = "k"})
  local confirmations = setmetatable({}, {__mode = "k"})

  local function currentShop(view)
    return view and shopView == view and (not view.scope or mode == view.scope and runtime.scope == mode)
  end

  local function currentConfirm(view)
    return view and confirmView == view and (not view.shop or currentShop(view.shop))
  end

  local function leave()
    if runtime.scope == mode then runtime.scope = nil end
    mode, shopView = nil, nil
  end

  function ui.install_confirmation(confirm)
    if installedConfirmation == confirm then return end
    local init, close, showBuy = confirm.OnInit, confirm.OnClose, confirm.ShowBuyBtn
    local initToken = confirm.InitToken
    local _, buyEnv = upvalue(showBuy, "_ENV")
    local dataIndex = upvalue(showBuy, "activityData")
    local _, tokenEnv = upvalue(initToken, "_ENV")
    upvalue(init, "_ENV")

    local hooks = bridge.installation("商品兑换确认")
    hooks.stage_field(confirm, "OnInit", function(original)
      local args = original.argTable
      local data = args and args[3]
      local view = data and confirmations[data]
      if view then
        if not currentConfirm(view) or view.initialized or args[1] ~= view.gridId or data.gridId ~= view.gridId
            or data.plot or data.playerReturns then return end
      else
        if confirmView and confirmView.shop then return end
        view = {}
        confirmView = view
      end
      view.initialized, view.data = true, data
      view.windows = setmetatable({CloseWindow = function(_, name, ...)
        if name ~= confirmName() or currentConfirm(view) then return UIMgr:CloseWindow(name, ...) end
      end}, {__index = UIMgr})
      return ownedView(init, original, function() return currentConfirm(view) end, function()
        view.ready = true
        -- The original card confirmation creates its success callback inside InitToken.
        override(initToken, {UIMgr = view.windows}, tokenEnv)
      end)
    end)
    hooks.stage_field(confirm, "OnClose", function(...)
      confirmView = nil
      return close(...)
    end)
    hooks.stage_field(confirm, "ShowBuyBtn", function(button)
      local view = confirmView
      if not currentConfirm(view) then return end
      local environment = {
        UIMgr = view.windows,
        UIUtil = setmetatable({SetBtnText = function(_, ...) return UIUtil.SetBtnText(button, ...) end}, {__index = UIUtil}),
      }
      if view.shop then
        environment.ActivityDungeonService = setmetatable({[BUY] = function(count, gridId, callback)
          if not currentConfirm(view) or view.pending or gridId ~= view.gridId then return end
          local permit = {scope = view.shop.scope, gridId = gridId, buyCount = count, view = view, ui = ui, domain = market}
          view.pending, issuing = true, permit
          local ok, result = pcall(marketRequest, count, gridId, callback)
          issuing = nil
          if not ok then view.pending = false error(result, 0) end
          if not permit.sequence then view.pending = false end
          return result
        end}, {__index = ActivityDungeonService})
      end
      -- A return-shop success callback may still run after CloseWindow opens another confirmation.
      bindUpvalue(showBuy, dataIndex, view.data)
      override(showBuy, environment, buyEnv)
      return showBuy({onClick = {Set = function(_, callback)
        button.onClick:Set(function(...)
          if currentConfirm(view) and view.ready then return callback(...) end
        end)
      end}})
    end)
    hooks.apply()
    installedConfirmation = confirm
  end

  local function install()
    if installed then return end
    ld("ActivityDungeon")
    local _, handler = upvalue(net.AddListener, "handler")
    local service = ActivityDungeonService
    local originalRequest, originalListener = service[BUY], service[BOUGHT]
    local row = handler.handles[Proto.MsgIdByName[BOUGHT]]
    local found
    for _, entry in ipairs(row and row.table or {}) do
      if entry.func == originalListener and not entry.markRemove then found = true end
    end
    assert(found, "丰收市集缺少原兑换监听器")
    local shop, confirm = require(SHOP), require(CONFIRM)
    local initShop, closeShop, updateShop, showItems, shopMessage = shop.OnInit, shop.OnClose,
      shop.UpdateInfo, shop.ShowItem, shop.HandleMessage
    local _, requestEnv = upvalue(originalRequest, "_ENV")
    local _, listenEnv = upvalue(originalListener, "_ENV")
    local _, updateEnv = upvalue(updateShop, "_ENV")
    local shopIndex, originalShop = upvalue(updateShop, "Activity2ShopWindow")
    local _, itemsEnv = upvalue(showItems, "_ENV")
    upvalue(initShop, "_ENV")

    local hooks = bridge.installation("丰收市集")
    hooks.stage_environment(originalRequest, {Net = setmetatable({Send = function(name, msg, callback, onError, ...)
      local permit = issuing
      if not permit then return net.Send(name, msg, callback, onError, ...) end
      issuing = nil
      if name ~= BUY or msg.gridId ~= permit.gridId or msg.buyCount ~= permit.buyCount then return end
      requests[msg] = permit
      return net.Send(name, msg, callback, function(...)
        if currentConfirm(permit.view) then permit.view.pending = false end
        if onError then return onError(...) end
      end, ...)
    end}, {__index = net})}, requestEnv)
    hooks.stage_environment(originalListener, {
      ActivityDungeonData = setmetatable({UpdateBoughtItem = function(counts)
        local delivery = runtime.delivery
        if delivery and delivery.market then
          delivery.scope.info.boughtItem = counts
        else
          ActivityDungeonData.UpdateBoughtItem(counts)
        end
      end}, {__index = ActivityDungeonData}),
      UIMgr = setmetatable({SendWindowMessage = function(_, name, ...)
        local delivery = runtime.delivery
        if not (delivery and delivery.market) or name == configName() then
          return UIMgr:SendWindowMessage(name, ...)
        end
      end}, {__index = UIMgr}),
    }, listenEnv)

    local historyTime = setmetatable({FormatEnTime = function(value, ...)
      if value == noDeadline then return "" end
      return TimeUtil.FormatEnTime(value, ...)
    end}, {__index = TimeUtil})
    hooks.stage_field(shop, "OnInit", function(original)
      local permit = original.argTable and original.argTable[1]
      local view
      if permit and shopOpenings[permit] then
        if permit ~= shopView or not currentShop(permit) or permit.initialized then return end
        view = permit
      else
        if mode then return end
        view = {}
        shopView = view
      end
      view.initialized = true
      return ownedView(initShop, original, function() return currentShop(view) end, function() view.ready = true end)
    end)
    hooks.stage_field(shop, "OnClose", function(...)
      local activeConfirm = confirmView and confirmView.shop and confirmView.shop == shopView
      leave()
      if activeConfirm then
        confirmView = nil
        UIMgr:CloseWindow(confirmName())
      end
      return closeShop(...)
    end)
    hooks.stage_field(shop, "UpdateInfo", function(...)
      local view = shopView
      if not currentShop(view) or not view.ready then return end
      if view.scope then
        local scope = view.scope
        scope.info.boughtItem = market.bought()
        override(updateShop, {ActivityDungeonData = {GetActivityInfo = function() return scope.info end,
          GetActivityData = function() return scope.stage end}, TimeUtil = historyTime,
          T = function(id, ...) if id == 1527 then return HISTORY_LABEL end return T(id, ...) end}, updateEnv)
      else
        override(updateShop, {}, updateEnv)
      end
      -- The original section renderer can run after an older native list has been closed.
      bindUpvalue(updateShop, shopIndex, setmetatable({ShowItem = function(list, goods, noPlayAnim)
        if not currentShop(view) then return end
        override(showItems, {OpenWindow = function(name, layer, gridId, assets, data)
          if not currentShop(view) then return end
          if not view.scope then return OpenWindow(name, layer, gridId, assets, data) end
          if name ~= confirmName() or UIMgr:IsWindowOpen(name) then return end
          data.boughtNum = market.bought()[gridId] or 0
          local pending = {shop = view, gridId = gridId}
          confirmations[data], confirmView = pending, pending
          if OpenWindow(name, layer, gridId, assets, data) == false and confirmView == pending then confirmView = nil end
        end}, itemsEnv)
        return showItems(list, goods, noPlayAnim)
      end}, {__index = originalShop}))
      return updateShop(...)
    end)
    hooks.stage_field(shop, "HandleMessage", function(...)
      local delivery = runtime.delivery
      if not mode or delivery and delivery.market and delivery.scope == mode then return shopMessage(...) end
    end)

    ui.install_confirmation(confirm)
    hooks.apply()
    runtime.netHandler, listener, marketRequest, installed = handler, originalListener, originalRequest, true
  end

  function ui.open()
    if runtime.scope or opening then return end
    opening = true
    local ok, failure = pcall(function()
      for _, resource in ipairs({SHOP, CONFIRM}) do
        local window = WinResConfig[resource]
        assert(window and window.name and window.package and window.comName, "丰收市集缺少原窗口资源 " .. resource)
      end
      if UIMgr:IsWindowOpen(configName()) or UIMgr:IsWindowOpen(confirmName()) then return end
      local stage, counts = market.config(), market.bought()
      install()
      mode = {stage = stage, info = {baseInfo = {activityId = market.activityId, endStamp = noDeadline}, boughtItem = counts}}
      runtime.scope, shopView = mode, {scope = mode}
      shopOpenings[shopView] = true
      if OpenWindow(configName(), nil, shopView) == false then leave() return end
    end)
    opening = false
    if not ok then
      if mode and UIMgr:IsWindowOpen(configName()) then UIMgr:CloseWindow(configName()) end
      leave()
      print("[Offline] 丰收市集历史入口加载失败：" .. tostring(failure))
      bridge.warn("本地丰收市集暂不可用")
    end
  end

  function ui.capture(name, msg, sequence)
    local permit = name == BUY and requests[msg]
    if not permit or not ui.current(permit) or permit.gridId ~= msg.gridId or permit.buyCount ~= msg.buyCount
        or permit.sequence and permit.sequence ~= sequence then return end
    permit.sequence = sequence
    return permit
  end

  function ui.current(context)
    return context.scope == mode and currentConfirm(context.view)
  end

  function ui.delivery_reader(_, receipt)
    return function() return {rewards = receipt.rewards, boughtItem = market.bought()} end
  end

  function ui.discard(context)
    if currentShop(context.view.shop) then require(SHOP).UpdateInfo(true) end
  end

  function ui.dispatch(context, responseId, _, envelope)
    return bridge.dispatch_owned(runtime, net, responseId, envelope, listener, {scope = context.scope, market = true})
  end

  return ui
end

return M
