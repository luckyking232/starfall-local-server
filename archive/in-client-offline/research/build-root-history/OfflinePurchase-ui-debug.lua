local M = {}

local FIRST_PRODUCT_ID = 25000201
local LAST_PRODUCT_ID = 25000210
local PRODUCT_TYPE_GIFT = 3
local TUPLE_TYPE_ITEM = 1
local SOURCE_CRYSTAL = 21000002
local OPAL = 21000001

local function clone(value, seen)
  if type(value) ~= "table" then
    return value
  end
  seen = seen or {}
  if seen[value] then
    return seen[value]
  end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do
    result[clone(key, seen)] = clone(item, seen)
  end
  return result
end

local function requireSession(store, session)
  if session == nil then
    local profile = store.load()
    session = type(profile) == "table" and profile.transactionSession or nil
  end
  if type(session) ~= "number" or session % 1 ~= 0 or session < 1 then
    error("礼包会话 session 必须为正整数：" .. tostring(session))
  end
  return session
end

local function requireSequence(head)
  local sequence = type(head) == "table" and head.sequence or nil
  if sequence == nil or tostring(sequence) == "" then
    error("礼包请求缺少 sequence，无法构造幂等键")
  end
  return tostring(sequence)
end

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tableName .. " 配置：" .. tostring(id))
  end
  return config
end

local function productConfig(id)
  if type(id) ~= "number" or id % 1 ~= 0
      or id < FIRST_PRODUCT_ID or id > LAST_PRODUCT_ID then
    error("仅支持已核对的常驻礼包，不支持该商品：" .. tostring(id))
  end
  local config = requireConfig(id, "BasePayProduct")
  if config.id ~= id or config.type ~= 3 or config.shop_group ~= 2 or config.banner_group ~= 1 then
    error("常驻礼包配置类型不符：" .. tostring(id))
  end
  if type(config.price) ~= "number" or config.price <= 0 then
    error("常驻礼包原价配置无效：" .. tostring(id))
  end
  if config.sell_limit_type ~= 4 or config.sell_limit_max ~= 1 then
    error("常驻礼包不是永久限购一次：" .. tostring(id))
  end
  if type(config.sell_level) ~= "table" or #config.sell_level ~= 2 then
    error("常驻礼包缺少等级范围：" .. tostring(id))
  end
  for _, field in ipairs({"first_diamond", "first_bindDiamond", "day_diamond", "day_bindDiamond"}) do
    if (config[field] or 0) ~= 0 then
      error("常驻礼包包含尚未核对的奖励字段：" .. tostring(id) .. " " .. field)
    end
  end
  for _, field in ipairs({"diamond", "bindDiamond", "extra_diamond", "extra_bindDiamond"}) do
    local count = config[field] or 0
    if type(count) ~= "number" or count % 1 ~= 0 or count < 0 then
      error("常驻礼包货币字段无效：" .. tostring(id) .. " " .. field)
    end
  end
  return config
end

local function allocateItemUid(profile)
  local nextUid = math.tointeger(profile.nextItemUid or 100000)
  if not nextUid then
    error("存档 nextItemUid 无效")
  end
  local used = {}
  for _, item in ipairs(profile.items or {}) do
    used[tostring(item.itemUid)] = true
  end
  repeat
    nextUid = nextUid + 1
  until not used[tostring(nextUid)]
  profile.nextItemUid = nextUid
  return nextUid
end

local function grantItem(profile, itemId, count)
  requireConfig(itemId, "BaseItem")
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then
      item.count = (item.count or 0) + count
      return item
    end
  end
  profile.items = profile.items or {}
  local item = {
    itemUid = allocateItemUid(profile),
    uin = profile.actor.uin,
    itemId = itemId,
    count = count,
    expireStamp = 0,
  }
  table.insert(profile.items, item)
  return item
end

local function grantReward(profile, rewards, itemId, count)
  if count == 0 then
    return
  end
  local item = grantItem(profile, itemId, count)
  table.insert(rewards, {
    tupleType = TUPLE_TYPE_ITEM,
    itemId = itemId,
    count = count,
    uid = item.itemUid,
  })
end

local function applyPurchase(profile, id)
  local config = productConfig(id)
  local level = profile.actor.level or 1
  if level < config.sell_level[1] or level > config.sell_level[2] then
    error("等级不满足常驻礼包要求：" .. tostring(id))
  end
  local current = profile.localPurchase
  if (current.limitRecord[id] or 0) >= config.sell_limit_max then
    error("超过常驻礼包限购次数：" .. tostring(id))
  end
  local rewards = {}
  for _, text in ipairs(config.rewards or {}) do
    local tupleType, itemId, count = tostring(text):match("^(%d+):(%d+):(%d+)$")
    if not tupleType then
      error("常驻礼包奖励格式无效：" .. tostring(id) .. " " .. tostring(text))
    end
    tupleType = tonumber(tupleType)
    if tupleType ~= TUPLE_TYPE_ITEM then
      error("常驻礼包奖励类型尚未核对：" .. tostring(text))
    end
    grantReward(profile, rewards, tonumber(itemId), tonumber(count))
  end
  grantReward(profile, rewards, OPAL, (config.bindDiamond or 0) + (config.extra_bindDiamond or 0))
  grantReward(profile, rewards, SOURCE_CRYSTAL, (config.diamond or 0) + (config.extra_diamond or 0))
  current.limitRecord[id] = (current.limitRecord[id] or 0) + 1
  current.isBought = true
  current.claims[id] = {productId = id, localFree = true, settledAt = os.time()}
  profile.itemsDirty = true
  return {
    reward = rewards,
    monthCardDay = clone(current.monthCardDay),
    limitRecord = clone(current.limitRecord),
    isBought = current.isBought,
  }
end

local function installUi()
  local function log(text)
    local file = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_purchase_ui.txt", "a")
    if file then file:write(text .. "\n") file:close() end
  end
  log("installUi")
  local originalRequire = require
  require = function(name)
    local module = originalRequire(name)
    if name == "ShopGiftTipsWindow" then
      log("window-module " .. tostring(type(module)) .. " installed=" .. tostring(type(module) == "table" and module._offlineLocalPurchase))
    end
    if name == "ShopGiftTipsWindow" and type(module) == "table"
        and type(module.UpdateInfo) == "function" and not module._offlineLocalPurchase then
      module._offlineLocalPurchase = true
      local originalUpdate = module.UpdateInfo
      module.UpdateInfo = function(...)
        log("update-begin")
        local result = originalUpdate(...)
        log("update-original-end")
        local uis, product
        for index = 1, 16 do
          local name, value = debug.getupvalue(originalUpdate, index)
          log("upvalue " .. tostring(index) .. " name=" .. tostring(name) .. " type=" .. tostring(type(value))
            .. " id=" .. tostring(type(value) == "table" and value.id))
          if not name then
            break
          elseif name == "uis" then
            uis = value
          elseif name == "productData" then
            product = value
          end
        end
        if type(uis) == "table" and type(product) == "table"
            and product.id >= FIRST_PRODUCT_ID and product.id <= LAST_PRODUCT_ID then
          uis.Main.GiftBuyPrice.GiftBuyPrice3.NumberTxt.text = "本地免费"
          uis.Main.GiftBuyPrice.c2Ctr.selectedIndex = 2
          log("local-free-applied")
        else
          log("local-free-not-applied")
        end
        return result
      end
    end
    return module
  end
end

function M.new(store, session)
  if type(store) ~= "table" or type(store.load) ~= "function"
      or type(store.save) ~= "function" or type(store.settle_once) ~= "function" then
    error("OfflinePurchase 需要带事务的存档 store")
  end
  local sessionKey = requireSession(store, session)
  local purchase = {
    handlers = {},
    localSimulation = true,
    localFree = true,
    realPaymentDisabled = true,
  }

  installUi()

  local function state(profile)
    local current = profile.localPurchase
    if not current or current.localSimulation ~= true or current.localFree ~= true then
      error("本地礼包存档缺少本地免费标记")
    end
    return current
  end

  function purchase.initialize_profile()
    local profile = store.load()
    if not profile or not profile.actor then
      error("没有可初始化的本地礼包存档")
    end
    if profile.localPurchase then
      return state(profile)
    end
    profile.localPurchase = {
      localSimulation = true,
      localFree = true,
      realPaymentDisabled = true,
      limitRecord = {},
      monthCardDay = {},
      monthCardReward = {},
      claims = {},
      isBought = false,
    }
    store.save(profile)
    return profile.localPurchase
  end

  purchase.handlers.GetPurchaseProductsReq = function(msg)
    if type(msg) ~= "table" or type(msg.productTypes) ~= "table" then
      error("商品列表请求缺少 productTypes")
    end
    local wanted = false
    for _, productType in ipairs(msg.productTypes) do
      wanted = wanted or productType == PRODUCT_TYPE_GIFT
    end
    local result = {}
    if wanted then
      for id = FIRST_PRODUCT_ID, LAST_PRODUCT_ID do
        productConfig(id)
        table.insert(result, {
          id = id,
          productType = PRODUCT_TYPE_GIFT,
          endStamp = -1,
          shelfArea = 1,
          newTag = false,
        })
      end
    end
    return {list = result, shopLabels = {}}
  end

  purchase.handlers.PurchaseGetReq = function(_msg)
    local current = state(store.load())
    return {
      monthCardDay = clone(current.monthCardDay),
      monthCardReward = clone(current.monthCardReward),
      limitRecord = clone(current.limitRecord),
      isBought = current.isBought,
    }
  end

  purchase.handlers.PurchaseBuyReq = function(msg, head)
    if type(msg) ~= "table" then
      error("礼包购买请求为空")
    end
    local id = msg.id
    productConfig(id)
    local key = "purchase:PurchaseBuyReq:" .. sessionKey .. ":" .. requireSequence(head)
    local _, response = store.settle_once(key, function(profile)
      state(profile)
      return applyPurchase(profile, id)
    end)
    return response
  end

  purchase.handlers.CreatePayOrderReq = function(_msg)
    error("真实支付已禁用：单机版只提供本地免费礼包，不创建线上订单")
  end

  return purchase
end

return M
