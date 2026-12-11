local bag = require("OfflineBag")
local mini2 = require("OfflineHistoricalMini2")
local config = require("OfflineHistoricalMiniGame").config
local M = {}
local ACTIVITY, SHOP, WHEAT = mini2.activityId, 70420002, 21001002
local MAX_COUNT = 0x7fffffff
local prizes = {
  [70430201] = 21100004, [70430202] = 21100001, [70430203] = 21000002,
  [70430215] = 21090009, [70430216] = 21040003, [70430217] = 21020014,
  [70430218] = 21020007, [70430219] = 21020002, [70430220] = 21030201,
  [70430221] = 21000003, [70430222] = 21010001, [70430223] = 21010103,
}
local deferred = {
  [70430211] = "头像框解锁与重复兑换规则待核对",
  [70430212] = "背景道具解锁与重复兑换规则待核对",
  [70430214] = "曲目解锁与重复兑换规则待核对",
  [70430231] = "不限量商品的购买次数规则待核对",
  [70430232] = "不限量商品的购买次数规则待核对",
  [70430233] = "不限量商品的购买次数规则待核对",
}

local function uint(value, maximum)
  local n = type(value) == "number" and math.tointeger(value)
  if n and n >= 0 and n <= maximum then return n end
end

local function requestValues(msg)
  if type(msg) == "table" then
    return uint(msg.gridId, MAX_COUNT), uint(msg.buyCount, MAX_COUNT)
  end
end

local function refuse(reason)
  error({_offlineDisabledReason = reason}, 0)
end

local function stageConfig()
  local stage = mini2.config()
  local shop, wheat = config(SHOP, "BaseActivityShop"), config(WHEAT, "BaseItem")
  assert(stage.id == mini2.stageId and stage.shop_id == SHOP and stage.token_id == WHEAT
    and shop and shop.id == SHOP and shop.token_id == WHEAT
    and wheat and wheat.id == WHEAT and wheat.activity_id == ACTIVITY and not wheat.limitTime,
    "丰收市集分期或麦穗归属待核对")
  return stage
end

local function tuple(list)
  return type(list) == "table" and #list == 1 and list[1]
end

local function purchase(gridId, count)
  local grid = config(gridId, "BaseActivityShopGrid")
  if not grid or grid.id ~= gridId or grid.activity_shop_id ~= SHOP then refuse("货格不属于本地丰收市集") end
  local itemId = prizes[gridId]
  if not itemId then refuse(deferred[gridId] or "此商品的兑换规则待核对") end
  local max = uint(grid.sell_limit_time, MAX_COUNT)
  if not max or max == 0 then refuse("商品限购配置无效") end
  local rawPrice = tuple(grid.sell_price)
  local price = type(rawPrice) == "string" and math.tointeger(rawPrice:match("^1:" .. WHEAT .. ":(%d+)$"))
  if not price or price < 1 or price > MAX_COUNT // count then refuse("商品麦穗价格超出范围或归属无效") end
  local reward, reason = bag.parse_permanent_item_reward(tuple(grid.item), count, "丰收市集")
  if not reward then refuse(reason) end
  local item = config(reward.itemId, "BaseItem")
  if reward.itemId ~= itemId or item.id ~= itemId or item.activity_id or item.limit_count
      or item.type == 109 or item.type == 110 then
    refuse("商品奖项归属、持有上限或权益规则待核对")
  end
  return price * count, reward, max
end

local function bought(profile)
  local activities = profile.historicalMarkets
  local shops = activities and activities[ACTIVITY]
  local state = shops and shops[SHOP]
  local counts = {}
  for grid, count in pairs(state or {}) do
    if not uint(grid, MAX_COUNT) or grid == 0 or not uint(count, MAX_COUNT) then refuse("丰收市集已购次数无效") end
    counts[grid] = count
  end
  return counts
end

function M.new(store, session, slot, now)
  local market = {handlers = {}, activityId = ACTIVITY, config = stageConfig, request_values = requestValues}
  local prefix = table.concat({"historicalMarket", slot, ACTIVITY, SHOP, session, ""}, ":")

  function market.bought()
    return bought(store.load())
  end

  market.handlers.ActivityStageShopBuyReq = function(msg, head, context)
    local gridId, count = requestValues(msg)
    if not gridId or gridId == 0 or not count or count == 0 then
      return {_offlineDisabledReason = "商品编号或购买数量无效"}
    end
    if not context then return {_offlineDisabledReason = "请从本地历史模式的丰收市集确认兑换"} end
    local ok, response, applied = pcall(function()
      local sequence = uint(head.sequence, 0xffffffff)
      if not sequence then refuse("集市请求序号无效") end
      local stage = stageConfig()
      local sourceStage = context.scope.stage
      if context.domain ~= market or sourceStage.id ~= stage.id or sourceStage.show_id ~= stage.show_id
          or sourceStage.shop_id ~= SHOP or sourceStage.token_id ~= WHEAT or context.scope.info.baseInfo.activityId ~= ACTIVITY
          or context.gridId ~= gridId or context.buyCount ~= count then
        refuse("集市购买来源或分期归属无效")
      end
      local identity = gridId .. ":" .. count
      local changed, receipt = store.settle_once(prefix .. sequence, function(profile)
        local cost, reward, max = purchase(gridId, count)
        local counts = bought(profile)
        local already = counts[gridId] or 0
        if count > max - already then refuse("超过丰收市集商品剩余限购次数") end
        local stamp = now()
        local source, failure = bag.single_permanent_cost(profile, WHEAT, cost, stamp)
        if not source then refuse(failure) end
        -- Grant before removing a depleted cost stack so its UID stays occupied during allocation.
        local item = bag.grant_permanent_item(profile, reward, stamp)
        bag.consume_item_stack(profile, source, cost)
        profile.itemsDirty = true
        counts[gridId] = already + count
        profile.historicalMarkets = profile.historicalMarkets or {}
        local shops = profile.historicalMarkets[ACTIVITY] or {}
        profile.historicalMarkets[ACTIVITY] = shops
        shops[SHOP] = counts
        return {identity = identity, response = {boughtItem = counts, rewards = {{item = {
          tupleType = ProtoEnum.TUPLE_TYPE.ITEM, itemId = reward.itemId, count = reward.count,
          uid = assert(math.tointeger(item.itemUid)),
        }, changeItem = {}, isNew = false}}}}
      end)
      if type(receipt) ~= "table" or receipt.identity ~= identity or type(receipt.response) ~= "table" then
        refuse("集市购买回执归属无效")
      end
      return receipt.response, changed
    end)
    if ok then return response, applied end
    if type(response) == "table" and response._offlineDisabledReason then return response end
    error(response, 0)
  end

  return market
end

return M
