local M = {}

local TUPLE_TYPE_ITEM = 1
local DEFAULT_NEXT_ITEM_UID = 100000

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

local function requireSequence(head)
  local sequence = type(head) == "table" and head.sequence or nil
  if sequence == nil or tostring(sequence) == "" then
    error("购买请求缺少 sequence，无法构造幂等键")
  end
  return tostring(sequence)
end

local function requireSession(store, session)
  if session == nil then
    local profile = store.load()
    session = type(profile) == "table" and profile.transactionSession or nil
    if session == nil then
      session = 1
    end
  end
  if type(session) ~= "number" or session % 1 ~= 0 or session < 1 then
    error("商店会话 session 必须为正整数：" .. tostring(session))
  end
  return session
end

local function requireConfig(id, tableName)
  local config = TableData.GetConfig(id, tableName)
  if not config then
    error("缺少 " .. tableName .. " 配置：" .. tostring(id))
  end
  return config
end

local function parseTuple(text, label)
  if type(text) ~= "string" then
    error(label .. " 必须是 type:itemId:count 字符串：" .. tostring(text))
  end
  local tupleType, itemId, count = text:match("^(%d+):(%d+):(%d+)$")
  if not tupleType then
    error(label .. " 无法按 type:itemId:count 解析：" .. tostring(text))
  end
  tupleType = tonumber(tupleType)
  itemId = tonumber(itemId)
  count = tonumber(count)
  if itemId < 1 or count < 1 then
    error(label .. " 数值非法：" .. tostring(text))
  end
  return tupleType, itemId, count
end

local function normalizeUid(value)
  if type(value) == "number" then
    local integer = math.tointeger(value)
    if not integer then
      return nil
    end
    return string.format("%d", integer)
  end
  if type(value) == "string" then
    local digits = value:match("^(%d+)$")
    if not digits then
      return nil
    end
    local integer = math.tointeger(tonumber(digits))
    if integer then
      return string.format("%d", integer)
    end
    return digits
  end
  return nil
end

local function findGrid(profile, gridId)
  for _, shop in ipairs(profile.shopList or {}) do
    if type(shop) == "table" then
      for _, grid in ipairs(shop.goods or {}) do
        if type(grid) == "table" and grid.gridId == gridId then
          return shop, grid
        end
      end
    end
  end
  return nil, nil
end

local function requireWindowStamp(grid, field)
  local stamp = grid[field]
  if stamp == nil then
    return 0
  end
  if type(stamp) ~= "number" or stamp % 1 ~= 0 then
    error("货架时间字段无效：" .. tostring(grid.gridId) .. " " .. field .. "=" .. tostring(stamp))
  end
  return stamp
end

local function checkWindow(grid, current)
  if type(current) ~= "number" or current % 1 ~= 0 then
    error("本地时间无效：" .. tostring(current))
  end
  local startTime = requireWindowStamp(grid, "startTime")
  local endTime = requireWindowStamp(grid, "endTime")
  local unlockTime = requireWindowStamp(grid, "unlockTime")
  if startTime ~= 0 and current < startTime then
    error("商品尚未开始售卖：" .. tostring(grid.gridId))
  end
  if unlockTime ~= 0 and current < unlockTime then
    error("商品尚未解锁：" .. tostring(grid.gridId))
  end
  if endTime ~= 0 and current > endTime then
    error("商品售卖已结束：" .. tostring(grid.gridId))
  end
end

local function itemBalance(items, itemId)
  local total = 0
  for _, item in ipairs(items or {}) do
    if type(item) == "table" and item.itemId == itemId then
      total = total + (item.count or 0)
    end
  end
  return total
end

local function deductItem(items, itemId, amount)
  local remaining = amount
  for _, item in ipairs(items or {}) do
    if remaining <= 0 then
      break
    end
    if type(item) == "table" and item.itemId == itemId then
      local take = math.min(item.count or 0, remaining)
      item.count = (item.count or 0) - take
      remaining = remaining - take
    end
  end
end

local function allocateItemUid(profile)
  local integer = math.tointeger(profile.nextItemUid or DEFAULT_NEXT_ITEM_UID)
  if not integer then
    error("存档 nextItemUid 无效：" .. tostring(profile.nextItemUid))
  end
  local used = {}
  for _, item in ipairs(profile.items or {}) do
    local uid = normalizeUid(type(item) == "table" and item.itemUid or nil)
    if uid then
      used[uid] = true
    end
  end
  repeat
    integer = integer + 1
  until not used[string.format("%d", integer)]
  profile.nextItemUid = integer
  return integer
end

local function grantItem(profile, itemId, count)
  for _, item in ipairs(profile.items or {}) do
    if type(item) == "table" and item.itemId == itemId then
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
    expireStamp = 0
  }
  table.insert(profile.items, item)
  return item
end

local function applyPurchase(profile, gridId, num, current)
  local shop, grid = findGrid(profile, gridId)
  if not shop then
    error("未知货架：" .. tostring(gridId))
  end
  if shop.isOpen ~= true and shop.isOpen ~= 1 then
    error("商店未开启：" .. tostring(shop.typeId))
  end
  if grid.unlocked ~= true and grid.unlocked ~= 1 then
    error("商品未解锁：" .. tostring(gridId))
  end
  checkWindow(grid, current)
  local gridConfig = requireConfig(gridId, "BaseShopGrid")
  local limit = gridConfig.sell_limit_time
  if type(limit) ~= "number" or limit % 1 ~= 0 then
    error("BaseShopGrid 缺少限购字段：" .. tostring(gridId))
  end
  local bought = grid.boughtNum or 0
  if type(bought) ~= "number" or bought % 1 ~= 0 or bought < 0 then
    error("货架已购次数无效：" .. tostring(gridId))
  end
  if limit ~= -1 and bought + num > limit then
    error("超出限购数量：" .. tostring(gridId) .. "（限购 " .. limit .. "，已购 " .. bought .. "，请求 " .. num .. "）")
  end
  local pool = requireConfig(grid.goodsId, "BaseShopPool")
  local rewardType, rewardItemId, rewardCount = parseTuple(pool.item, "BaseShopPool.item")
  if rewardType ~= TUPLE_TYPE_ITEM then
    error("不支持的奖励类型：" .. tostring(rewardType) .. "（goodsId=" .. tostring(grid.goodsId) .. "，仅支持普通物品）")
  end
  local priceType, priceItemId, priceCount = parseTuple(pool.sell_price, "BaseShopPool.sell_price")
  if priceType ~= TUPLE_TYPE_ITEM then
    error("不支持的货币类型：" .. tostring(priceType) .. "（goodsId=" .. tostring(grid.goodsId) .. "，真实付费或未识别类型不予成交）")
  end
  local totalPrice = priceCount * num
  if itemBalance(profile.items, priceItemId) < totalPrice then
    error("货币不足：" .. tostring(priceItemId) .. " 需要 " .. totalPrice .. "，持有 " .. itemBalance(profile.items, priceItemId))
  end
  deductItem(profile.items, priceItemId, totalPrice)
  local grantTotal = rewardCount * num
  local stack = grantItem(profile, rewardItemId, grantTotal)
  grid.boughtNum = bought + num
  profile.shopDirty = true
  profile.itemsDirty = true
  return {
    goods = {
      {
        tupleType = TUPLE_TYPE_ITEM,
        itemId = rewardItemId,
        count = grantTotal,
        uid = stack.itemUid
      }
    },
    shop = clone(shop)
  }
end

function M.new(store, session, clock)
  if type(store) ~= "table" or type(store.settle_once) ~= "function" then
    error("OfflineShop 需要带 settle_once 的存档 store")
  end
  if clock ~= nil and type(clock) ~= "function" then
    error("OfflineShop clock 必须是函数：" .. tostring(clock))
  end
  local now = clock or os.time
  local sessionKey = requireSession(store, session)
  local shop = {handlers = {}}

  local function settle(requestName, head, mutator)
    local key = "shop:" .. requestName .. ":" .. sessionKey .. ":" .. requireSequence(head)
    local _, result = store.settle_once(key, mutator)
    return result
  end

  shop.handlers.BuyShopGoodsReq = function(msg, head)
    if type(msg) ~= "table" then
      error("购买请求为空")
    end
    if type(msg.gridId) ~= "number" or msg.gridId % 1 ~= 0 then
      error("货架编号无效：" .. tostring(msg.gridId))
    end
    if type(msg.num) ~= "number" or msg.num % 1 ~= 0 or msg.num < 1 then
      error("购买数量无效：" .. tostring(msg.num))
    end
    local gridId = msg.gridId
    local num = msg.num
    return settle("BuyShopGoodsReq", head, function(profile)
      return applyPurchase(profile, gridId, num, now())
    end)
  end

  return shop
end

return M
