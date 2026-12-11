local root = arg[1]
package.path = root .. "/patches/lua/?.lua;" .. package.path

local files = {}
local directories = {}
local function clone(value, seen)
  if type(value) ~= "table" then return value end
  seen = seen or {}
  if seen[value] then return seen[value] end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do result[clone(key, seen)] = clone(item, seen) end
  return result
end

Json = dofile(root .. "/outputs/game-source-134405/Json.lua")

CS = {
  System = {
    IO = {
      Directory = {
        CreateDirectory = function(path) directories[path] = true end,
        Exists = function(path) return directories[path] == true end,
      },
      File = {
        Exists = function(path) return files[path] ~= nil end,
        ReadAllText = function(path)
          if files[path] == nil then error("missing file") end
          return files[path]
        end,
        WriteAllText = function(path, text) files[path] = text end,
        Copy = function(source, target, overwrite)
          if files[target] ~= nil and not overwrite then error("target exists") end
          files[target] = files[source]
        end,
        Delete = function(path) files[path] = nil end,
      },
    },
  },
}
Application = {persistentDataPath = "/mem"}

local COIN = 21000201
local GEM = 21000003
local TOKEN = 21100004
local NEW_ITEM = 21000005
local CARD_ID = 90000001

local GRID_A, GOODS_A = 23010101, 23110101
local GRID_B, GOODS_B = 23010102, 23110102
local GRID_CARD, GOODS_CARD = 23010103, 23110103
local GRID_PAY, GOODS_PAY = 23010104, 23110104
local GRID_FUTURE, GOODS_FUTURE = 23010105, 23110105
local GRID_ENDED, GOODS_ENDED = 23010106, 23110106
local GRID_LOCKEDTIME, GOODS_LOCKEDTIME = 23010107, 23110107
local GRID_OPENWIN, GOODS_OPENWIN = 23010108, 23110108
local GRID_LOCKED, GOODS_LOCKED = 23010109, 23110109
local GRID_NOGRIDCFG, GOODS_NOGRIDCFG = 23010110, 23110110
local GRID_NOPOOL, GOODS_NOPOOL = 23010111, 23110111
local GRID_BADPRICE, GOODS_BADPRICE = 23010112, 23110112
local GRID_NEW, GOODS_NEW = 23010113, 23110113
local GRID_SHOP2, GOODS_SHOP2 = 23020101, 23120101

local NOW = 1800000000
local UID_BIG = 9007199254740993

-- 最小合成 TableData（结构与真实 BaseShopGrid/BaseShopPool 一致，不复制真实配置行）
local baseShopGrid = {
  [GRID_A] = {id = GRID_A, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = 5, open_condition = {"70020100:1"}, sort_index = 101},
  [GRID_B] = {id = GRID_B, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 100},
  [GRID_CARD] = {id = GRID_CARD, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = 1, open_condition = {"70020100:1"}, sort_index = 99},
  [GRID_PAY] = {id = GRID_PAY, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = 1, open_condition = {"70020100:1"}, sort_index = 98},
  [GRID_FUTURE] = {id = GRID_FUTURE, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 97},
  [GRID_ENDED] = {id = GRID_ENDED, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 96},
  [GRID_LOCKEDTIME] = {id = GRID_LOCKEDTIME, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 95},
  [GRID_OPENWIN] = {id = GRID_OPENWIN, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 94},
  [GRID_LOCKED] = {id = GRID_LOCKED, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 93},
  [GRID_NOPOOL] = {id = GRID_NOPOOL, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 92},
  [GRID_BADPRICE] = {id = GRID_BADPRICE, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 91},
  [GRID_NEW] = {id = GRID_NEW, shop_type = 1, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 90},
  [GRID_SHOP2] = {id = GRID_SHOP2, shop_type = 2, reset_type = 1, reset_time = {"3:010500:MX0"}, sell_limit_time = -1, open_condition = {"70020100:1"}, sort_index = 89},
}

local baseShopPool = {
  [GOODS_A] = {id = GOODS_A, grid_id = GRID_A, item = "1:21100004:2", sell_price = "1:21000201:30", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_B] = {id = GOODS_B, grid_id = GRID_B, item = "1:21000003:100", sell_price = "1:21000201:10", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_CARD] = {id = GOODS_CARD, grid_id = GRID_CARD, item = "2:90000001:1", sell_price = "1:21000201:500", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_PAY] = {id = GOODS_PAY, grid_id = GRID_PAY, item = "1:21100004:1", sell_price = "9:1:600", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_FUTURE] = {id = GOODS_FUTURE, grid_id = GRID_FUTURE, item = "1:21100004:1", sell_price = "1:21000201:5", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_ENDED] = {id = GOODS_ENDED, grid_id = GRID_ENDED, item = "1:21100004:1", sell_price = "1:21000201:5", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_LOCKEDTIME] = {id = GOODS_LOCKEDTIME, grid_id = GRID_LOCKEDTIME, item = "1:21100004:1", sell_price = "1:21000201:5", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_OPENWIN] = {id = GOODS_OPENWIN, grid_id = GRID_OPENWIN, item = "1:21100004:1", sell_price = "1:21000201:5", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_LOCKED] = {id = GOODS_LOCKED, grid_id = GRID_LOCKED, item = "1:21100004:1", sell_price = "1:21000201:5", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_BADPRICE] = {id = GOODS_BADPRICE, grid_id = GRID_BADPRICE, item = "1:21100004:1", sell_price = "1:21000201", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_NEW] = {id = GOODS_NEW, grid_id = GRID_NEW, item = "1:21000005:7", sell_price = "1:21000201:10", prob = 10000, open_condition = {"70020100:1"}},
  [GOODS_SHOP2] = {id = GOODS_SHOP2, grid_id = GRID_SHOP2, item = "1:21100004:1", sell_price = "1:21000201:5", prob = 10000, open_condition = {"70020100:1"}},
}

local configTables = {
  BaseShopGrid = baseShopGrid,
  BaseShopPool = baseShopPool,
}

TableData = {
  GetConfig = function(id, tableName)
    local configTable = configTables[tableName]
    if not configTable then return nil end
    return configTable[id]
  end,
  GetTable = function(tableName)
    return configTables[tableName]
  end,
}

local profileModule = require("OfflineProfile")
local shopModule = require("OfflineShop")

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

local function assertTrue(value, message)
  if not value then
    error(message or "assertion failed")
  end
end

local function serialize(value)
  if type(value) ~= "table" then
    return tostring(value)
  end
  local keys = {}
  for key in pairs(value) do table.insert(keys, key) end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, key in ipairs(keys) do
    table.insert(parts, tostring(key) .. "=" .. serialize(value[key]))
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

local function gridOf(shop, gridId)
  for _, grid in ipairs(shop.goods or {}) do
    if grid.gridId == gridId then return grid end
  end
  return nil
end

local function shopOf(profile, typeId)
  for _, shop in ipairs(profile.shopList or {}) do
    if shop.typeId == typeId then return shop end
  end
  return nil
end

local function balanceOf(profile, itemId)
  local total = 0
  local found = false
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == itemId then
      total = total + item.count
      found = true
    end
  end
  if not found then return nil end
  return total
end

local function countByUid(profile, uid)
  for _, item in ipairs(profile.items or {}) do
    if item.itemUid == uid then return item.count end
  end
  return nil
end

local function itemByUid(profile, uid)
  for _, item in ipairs(profile.items or {}) do
    if item.itemUid == uid then return item end
  end
  return nil
end

local function defaultItems()
  return {
    {itemUid = 6001, uin = 10001, itemId = COIN, count = 200, expireStamp = 0},
    {itemUid = 6002, uin = 10001, itemId = COIN, count = 70, expireStamp = 0},
    {itemUid = 6003, uin = 10001, itemId = GEM, count = 5, expireStamp = 0},
    {itemUid = 6004, uin = 10001, itemId = TOKEN, count = 1, expireStamp = 0},
  }
end

local function defaultShopList()
  return {
    {
      uin = 10001, typeId = 1, refreshNum = 0, nextRefreshTime = 1900000000,
      isOpen = true, manorFreeCount = 0,
      goods = {
        {gridId = GRID_A, goodsId = GOODS_A, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = 0, unlockTime = 0},
        {gridId = GRID_B, goodsId = GOODS_B, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = 0, unlockTime = 0},
        {gridId = GRID_CARD, goodsId = GOODS_CARD, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = 0, unlockTime = 0},
        {gridId = GRID_PAY, goodsId = GOODS_PAY, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = 0, unlockTime = 0},
        {gridId = GRID_FUTURE, goodsId = GOODS_FUTURE, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = NOW + 1000, endTime = 0, unlockTime = 0},
        {gridId = GRID_ENDED, goodsId = GOODS_ENDED, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = NOW - 1, unlockTime = 0},
        {gridId = GRID_LOCKEDTIME, goodsId = GOODS_LOCKEDTIME, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = 0, unlockTime = NOW + 1000},
        {gridId = GRID_OPENWIN, goodsId = GOODS_OPENWIN, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = NOW - 100, endTime = NOW + 1000, unlockTime = NOW - 100},
        {gridId = GRID_LOCKED, goodsId = GOODS_LOCKED, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = false, startTime = 0, endTime = 0, unlockTime = 0},
        {gridId = GRID_NOGRIDCFG, goodsId = GOODS_NOGRIDCFG, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = 0, unlockTime = 0},
        {gridId = GRID_NOPOOL, goodsId = GOODS_NOPOOL, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = 0, unlockTime = 0},
        {gridId = GRID_BADPRICE, goodsId = GOODS_BADPRICE, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = 0, unlockTime = 0},
        {gridId = GRID_NEW, goodsId = GOODS_NEW, boughtNum = 0, nextRefreshTime = 1900000000, unlocked = true, startTime = 0, endTime = 0, unlockTime = 0},
      },
    },
    {
      uin = 10001, typeId = 2, refreshNum = 0, nextRefreshTime = 0,
      isOpen = false, manorFreeCount = 0,
      goods = {
        {gridId = GRID_SHOP2, goodsId = GOODS_SHOP2, boughtNum = 0, nextRefreshTime = 0, unlocked = true, startTime = 0, endTime = 0, unlockTime = 0},
      },
    },
  }
end

local function fixedClock()
  return NOW
end

local function newHarness(slot, options)
  options = options or {}
  local store = profileModule.new_store(slot)
  store.save({
    actor = {uin = 10001, name = "单机玩家", level = 1, exp = 0},
    items = options.items or defaultItems(),
    shopList = options.shopList or defaultShopList(),
    nextItemUid = options.nextItemUid or 100000,
    cardList = {},
    badges = {},
    teams = {},
    sceneInfos = {},
  })
  local clock = fixedClock
  if options.clock ~= nil then
    clock = options.clock
  end
  return store, shopModule.new(store, options.session, clock)
end

local function expectRejected(store, fn, message)
  local revisionBefore = store.revision()
  local snapshotBefore = serialize(store.load())
  local ok, err = pcall(fn)
  assertEqual(ok, false, message .. "（应被拒绝）")
  assertEqual(type(err), "string", message .. "（应返回错误文本）")
  assertEqual(store.revision(), revisionBefore, message .. "（存档版本不得变化）")
  assertEqual(serialize(store.load()), snapshotBefore, message .. "（存档内容不得变化）")
  return err
end

assertEqual(type(shopModule.new), "function", "OfflineShop.new 存在")
do
  local _, probe = newHarness("shop-probe")
  local names = {}
  for name in pairs(probe.handlers) do table.insert(names, name) end
  table.sort(names)
  assertEqual(serialize(names), serialize({"BuyShopGoodsReq"}), "handlers 仅包含 BuyShopGoodsReq")
end

-- 场景 A：一次购买——协议形状、扣费、发货、限购计数、脏标记
local storeA, shopA = newHarness("shop-a")
do
  local revisionBefore = storeA.revision()
  local rsp = shopA.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 1})
  assertEqual(storeA.revision(), revisionBefore + 1, "购买推进一次存档版本")
  local allowedRsp = {goods = true, shop = true}
  for key in pairs(rsp) do
    assertTrue(allowedRsp[key], "回执出现协议外字段：" .. tostring(key))
  end
  assertEqual(#rsp.goods, 1, "回执 goods 只有一条 ItemTuple")
  local tuple = rsp.goods[1]
  local allowedTuple = {tupleType = true, itemId = true, count = true, uid = true}
  for key in pairs(tuple) do
    assertTrue(allowedTuple[key], "ItemTuple 出现协议外字段：" .. tostring(key))
  end
  assertEqual(tuple.tupleType, 1, "tupleType=ITEM(1)")
  assertEqual(tuple.itemId, TOKEN, "ItemTuple.itemId 为奖励物品")
  assertEqual(tuple.count, 4, "ItemTuple.count = 单个 2 × num 2")
  assertEqual(tuple.uid, 6004, "ItemTuple.uid 为入账堆 itemUid")
  local shop = rsp.shop
  local allowedShop = {
    uin = true, typeId = true, refreshNum = true, nextRefreshTime = true,
    isOpen = true, goods = true, manorFreeCount = true,
  }
  for key in pairs(shop) do
    assertTrue(allowedShop[key], "ShopShowInfo 出现协议外字段：" .. tostring(key))
  end
  assertEqual(shop.uin, 10001, "shop.uin")
  assertEqual(shop.typeId, 1, "shop.typeId")
  assertEqual(shop.refreshNum, 0, "shop.refreshNum")
  assertEqual(shop.nextRefreshTime, 1900000000, "shop.nextRefreshTime")
  assertEqual(shop.isOpen, true, "shop.isOpen")
  assertEqual(shop.manorFreeCount, 0, "shop.manorFreeCount")
  local allowedGrid = {
    gridId = true, goodsId = true, boughtNum = true, nextRefreshTime = true,
    unlocked = true, startTime = true, endTime = true, unlockTime = true,
  }
  for _, grid in ipairs(shop.goods) do
    for key in pairs(grid) do
      assertTrue(allowedGrid[key], "ShopGridInfo 出现协议外字段：" .. tostring(key))
    end
  end
  assertEqual(gridOf(shop, GRID_A).boughtNum, 2, "回执内限购计数已更新")
  assertEqual(gridOf(shop, GRID_A).goodsId, GOODS_A, "回执内 goodsId 不变")
  local profile = storeA.load()
  assertEqual(countByUid(profile, 6001), 140, "单价 30 × 2 从首个货币堆扣除")
  assertEqual(countByUid(profile, 6002), 70, "第二货币堆不动")
  assertEqual(countByUid(profile, 6004), 5, "奖励入已有堆 1+4")
  assertEqual(countByUid(profile, 6003), 5, "其他物品不动")
  assertEqual(gridOf(shopOf(profile, 1), GRID_A).boughtNum, 2, "落盘限购计数")
  assertEqual(profile.shopDirty, true, "shopDirty 置位")
  assertEqual(profile.itemsDirty, true, "itemsDirty 置位")
end

-- 场景 B：跨堆扣费与 boughtNum 缺省（归档中 0 值不落字段）
local storeB, shopB = newHarness("shop-b")
do
  local rsp = shopB.handlers.BuyShopGoodsReq({gridId = GRID_B, num = 25}, {sequence = 1})
  assertEqual(rsp.goods[1].itemId, GEM, "不限购商品奖励 itemId")
  assertEqual(rsp.goods[1].count, 2500, "奖励 100 × 25")
  assertEqual(rsp.goods[1].uid, 6003, "奖励入已有金币堆")
  assertEqual(rsp.shop.typeId, 1, "回执商店")
  assertEqual(gridOf(rsp.shop, GRID_B).boughtNum, 25, "缺省 boughtNum 视为 0 后累加")
  local profile = storeB.load()
  assertEqual(countByUid(profile, 6001), 0, "跨堆扣费清空第一堆")
  assertEqual(countByUid(profile, 6002), 20, "跨堆扣费第二堆 70-50")
  assertEqual(balanceOf(profile, COIN), 20, "货币总额 270-250")
  assertEqual(countByUid(profile, 6003), 2505, "金币堆 5+2500")
end

-- 场景 C：创建奖励物品堆——nextItemUid 分配与 UID 冲突回避
do
  local storeC, shopC = newHarness("shop-c")
  local rsp = shopC.handlers.BuyShopGoodsReq({gridId = GRID_NEW, num = 3}, {sequence = 1})
  assertEqual(rsp.goods[1].itemId, NEW_ITEM, "新物品 itemId")
  assertEqual(rsp.goods[1].count, 21, "新物品 7 × 3")
  assertEqual(rsp.goods[1].uid, 100001, "新堆 itemUid 取 nextItemUid+1")
  local profile = storeC.load()
  assertEqual(profile.nextItemUid, 100001, "nextItemUid 落盘")
  local created = itemByUid(profile, 100001)
  assertEqual(created.uin, 10001, "新堆 uin 取 actor.uin")
  assertEqual(created.itemId, NEW_ITEM, "新堆 itemId")
  assertEqual(created.count, 21, "新堆 count")
  assertEqual(created.expireStamp, 0, "新堆 expireStamp")
  local allowedItem = {itemUid = true, uin = true, itemId = true, count = true, expireStamp = true}
  for key in pairs(created) do
    assertTrue(allowedItem[key], "ItemInfo 出现协议外字段：" .. tostring(key))
  end
  local second = shopC.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 2})
  assertEqual(second.goods[1].uid, 6004, "已有堆不加新 uid")
  assertEqual(storeC.load().nextItemUid, 100001, "已有堆入账不推进 nextItemUid")
end
do
  local items = defaultItems()
  table.insert(items, {itemUid = 7001, uin = 10001, itemId = GEM, count = 1, expireStamp = 0})
  local storeC2, shopC2 = newHarness("shop-c2", {items = items, nextItemUid = 7000})
  local rsp = shopC2.handlers.BuyShopGoodsReq({gridId = GRID_NEW, num = 1}, {sequence = 1})
  assertEqual(rsp.goods[1].uid, 7002, "nextItemUid 与现有堆冲突时跳过 7001")
  assertEqual(storeC2.load().nextItemUid, 7002, "冲突回避后 nextItemUid 落盘")
  assertEqual(countByUid(storeC2.load(), 7001), 1, "被占用的 7001 堆不被误写")
end

-- 场景 D：限购——达到上限拒绝，恰好买满允许，-1 不限购
do
  local storeD, shopD = newHarness("shop-d")
  shopD.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 1})
  shopD.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 3}, {sequence = 2})
  assertEqual(gridOf(shopOf(storeD.load(), 1), GRID_A).boughtNum, 5, "恰好买满限购 5")
  local err = expectRejected(storeD, function()
    shopD.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 3})
  end, "超过限购拒绝")
  assertTrue(err:find("限购") ~= nil, "错误需指明限购：" .. err)
  local storeD2, shopD2 = newHarness("shop-d2")
  expectRejected(storeD2, function()
    shopD2.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 6}, {sequence = 1})
  end, "单次 num 超限购拒绝")
  local storeD3, shopD3 = newHarness("shop-d3")
  for index = 1, 3 do
    shopD3.handlers.BuyShopGoodsReq({gridId = GRID_B, num = 3}, {sequence = index})
  end
  assertEqual(gridOf(shopOf(storeD3.load(), 1), GRID_B).boughtNum, 9, "sell_limit_time=-1 不限购")
end

-- 场景 E：货币不足——拒绝且不产生任何扣减
do
  local storeE, shopE = newHarness("shop-e")
  local err = expectRejected(storeE, function()
    shopE.handlers.BuyShopGoodsReq({gridId = GRID_B, num = 28}, {sequence = 1})
  end, "货币不足拒绝（280 > 270）")
  assertTrue(err:find("不足") ~= nil, "错误需指明不足：" .. err)
  local rsp = shopE.handlers.BuyShopGoodsReq({gridId = GRID_B, num = 27}, {sequence = 2})
  assertEqual(rsp.goods[1].count, 2700, "恰好花光允许")
  local profile = storeE.load()
  assertEqual(balanceOf(profile, COIN), 0, "货币恰好扣完")
  assertEqual(countByUid(profile, 6003), 2705, "奖励入账")
end

-- 场景 F：非法 num / 未知 grid / 非法 gridId / 空消息
do
  local storeF, shopF = newHarness("shop-f")
  local badNums = {0, -3, 1.5, "2", true}
  for index, num in ipairs(badNums) do
    expectRejected(storeF, function()
      shopF.handlers.BuyShopGoodsReq({gridId = GRID_A, num = num}, {sequence = 10 + index})
    end, "非法 num " .. tostring(num) .. " 拒绝")
  end
  expectRejected(storeF, function()
    shopF.handlers.BuyShopGoodsReq({gridId = GRID_A}, {sequence = 20})
  end, "缺失 num 拒绝")
  expectRejected(storeF, function()
    shopF.handlers.BuyShopGoodsReq({num = 1}, {sequence = 21})
  end, "缺失 gridId 拒绝")
  local errUnknown = expectRejected(storeF, function()
    shopF.handlers.BuyShopGoodsReq({gridId = 23999999, num = 1}, {sequence = 22})
  end, "未知 gridId 拒绝（不凭空创建商品）")
  assertTrue(errUnknown:find("货架") ~= nil, "错误需指明货架：" .. errUnknown)
  expectRejected(storeF, function()
    shopF.handlers.BuyShopGoodsReq({gridId = "23010101", num = 1}, {sequence = 23})
  end, "字符串 gridId 拒绝")
  expectRejected(storeF, function()
    shopF.handlers.BuyShopGoodsReq({gridId = 23010101.5, num = 1}, {sequence = 24})
  end, "非整数 gridId 拒绝")
  expectRejected(storeF, function()
    shopF.handlers.BuyShopGoodsReq(nil, {sequence = 25})
  end, "空消息拒绝")
  local profile = storeF.load()
  assertEqual(balanceOf(profile, COIN), 270, "全部拒绝后货币不变")
  assertEqual(gridOf(shopOf(profile, 1), GRID_A).boughtNum, 0, "全部拒绝后限购计数不变")
end

-- 场景 G：售卖窗口与开关——startTime/endTime/unlockTime/isOpen/unlocked
do
  local gNow = NOW
  local storeG, shopG = newHarness("shop-g", {clock = function() return gNow end})
  local errFuture = expectRejected(storeG, function()
    shopG.handlers.BuyShopGoodsReq({gridId = GRID_FUTURE, num = 1}, {sequence = 1})
  end, "startTime 未到拒绝")
  assertTrue(errFuture:find("开始") ~= nil or errFuture:find("窗口") ~= nil, "错误需指明未开始：" .. errFuture)
  local errEnded = expectRejected(storeG, function()
    shopG.handlers.BuyShopGoodsReq({gridId = GRID_ENDED, num = 1}, {sequence = 2})
  end, "endTime 已过拒绝")
  assertTrue(errEnded:find("结束") ~= nil, "错误需指明已结束：" .. errEnded)
  expectRejected(storeG, function()
    shopG.handlers.BuyShopGoodsReq({gridId = GRID_LOCKEDTIME, num = 1}, {sequence = 3})
  end, "unlockTime 未到拒绝")
  expectRejected(storeG, function()
    shopG.handlers.BuyShopGoodsReq({gridId = GRID_LOCKED, num = 1}, {sequence = 4})
  end, "unlocked=false 拒绝")
  local errClosed = expectRejected(storeG, function()
    shopG.handlers.BuyShopGoodsReq({gridId = GRID_SHOP2, num = 1}, {sequence = 5})
  end, "isOpen=false 商店拒绝")
  assertTrue(errClosed:find("开启") ~= nil or errClosed:find("未开") ~= nil, "错误需指明商店未开启：" .. errClosed)
  local ok = shopG.handlers.BuyShopGoodsReq({gridId = GRID_OPENWIN, num = 1}, {sequence = 6})
  assertEqual(ok.goods[1].itemId, TOKEN, "窗口内购买成功")
  gNow = NOW + 1000
  local boundary = shopG.handlers.BuyShopGoodsReq({gridId = GRID_OPENWIN, num = 1}, {sequence = 7})
  assertEqual(boundary.goods[1].itemId, TOKEN, "endTime 边界（now == endTime）仍可购买")
  gNow = NOW + 1001
  expectRejected(storeG, function()
    shopG.handlers.BuyShopGoodsReq({gridId = GRID_OPENWIN, num = 1}, {sequence = 8})
  end, "clock 走过 endTime 后拒绝")
end
do
  local storeG3 = profileModule.new_store("shop-g3")
  storeG3.save({
    actor = {uin = 10001, name = "单机玩家", level = 1, exp = 0},
    items = defaultItems(),
    shopList = defaultShopList(),
    nextItemUid = 100000,
    cardList = {},
    badges = {},
    teams = {},
    sceneInfos = {},
  })
  local shopG3 = shopModule.new(storeG3)
  local rsp = shopG3.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 1})
  assertEqual(rsp.goods[1].itemId, TOKEN, "缺省 clock 使用 os.time，无窗口商品可购买")
end

-- 场景 H：配置缺失与非常规类型——明确报错而不是虚假成功
do
  local storeH, shopH = newHarness("shop-h")
  expectRejected(storeH, function()
    shopH.handlers.BuyShopGoodsReq({gridId = GRID_NOGRIDCFG, num = 1}, {sequence = 1})
  end, "缺 BaseShopGrid 配置拒绝")
  local errCard = expectRejected(storeH, function()
    shopH.handlers.BuyShopGoodsReq({gridId = GRID_CARD, num = 1}, {sequence = 2})
  end, "卡牌类型奖励明确报错")
  assertTrue(errCard:find("类型") ~= nil, "错误需指明类型：" .. errCard)
  local errPay = expectRejected(storeH, function()
    shopH.handlers.BuyShopGoodsReq({gridId = GRID_PAY, num = 1}, {sequence = 3})
  end, "非普通物品货币（真实付费/未知类型）明确报错")
  assertTrue(errPay:find("类型") ~= nil, "错误需指明货币类型：" .. errPay)
  expectRejected(storeH, function()
    shopH.handlers.BuyShopGoodsReq({gridId = GRID_BADPRICE, num = 1}, {sequence = 4})
  end, "sell_price 格式非法拒绝")
  expectRejected(storeH, function()
    shopH.handlers.BuyShopGoodsReq({gridId = GRID_NOPOOL, num = 1}, {sequence = 5})
  end, "缺 BaseShopPool 配置拒绝")
  assertEqual(balanceOf(storeH.load(), COIN), 270, "全部拒绝后货币不变")
  baseShopPool[GOODS_NOPOOL] = {id = GOODS_NOPOOL, grid_id = GRID_NOPOOL, item = "1:21100004:1", sell_price = "1:21000201:5", prob = 10000, open_condition = {"70020100:1"}}
  local retry = shopH.handlers.BuyShopGoodsReq({gridId = GRID_NOPOOL, num = 1}, {sequence = 5})
  assertEqual(retry.goods[1].itemId, TOKEN, "补齐配置后同 sequence 可正常结算（失败不留回执）")
  baseShopPool[GOODS_NOPOOL] = nil
end

-- 场景 I：同会话幂等——同 sequence 返回首次完整回执且不重复发货
do
  local storeI, shopI = newHarness("shop-i")
  local first = shopI.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 9})
  local revisionBefore = storeI.revision()
  local snapshotBefore = serialize(storeI.load())
  local replay = shopI.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 9})
  assertEqual(serialize(replay), serialize(first), "同 sequence 重发返回首次完整回执")
  assertEqual(storeI.revision(), revisionBefore, "重发不推进存档版本")
  assertEqual(serialize(storeI.load()), snapshotBefore, "重发不重复扣费发货")
  local replayOtherNum = shopI.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 5}, {sequence = 9})
  assertEqual(serialize(replayOtherNum), serialize(first), "同 sequence 换参数仍返回首次回执")
  local second = shopI.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 10})
  assertEqual(second.goods[1].count, 2, "不同 sequence 正常购买")
  assertEqual(gridOf(second.shop, GRID_A).boughtNum, 3, "第二次购买限购计数")
  local replayAfter = shopI.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 9})
  assertEqual(serialize(replayAfter), serialize(first), "后续变更后重发仍返回首次回执")
  assertEqual(gridOf(replayAfter.shop, GRID_A).boughtNum, 2, "首次回执里的限购计数保持首次值")
  assertEqual(gridOf(shopOf(storeI.load(), 1), GRID_A).boughtNum, 3, "落盘为最新计数")
end

-- 场景 J：会话键——新会话同 sequence 合法购买，限购跨会话仍有效
do
  local storeJ = profileModule.new_store("shop-j")
  storeJ.save({
    actor = {uin = 10001, name = "单机玩家", level = 1, exp = 0},
    items = defaultItems(),
    shopList = defaultShopList(),
    nextItemUid = 100000,
    cardList = {},
    badges = {},
    teams = {},
    sceneInfos = {},
    transactionSession = 1,
  })
  local shopJ1 = shopModule.new(storeJ, 1)
  local firstJ = shopJ1.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 7})
  assertEqual(gridOf(firstJ.shop, GRID_A).boughtNum, 2, "会话 1 首次购买")
  do
    local p = storeJ.load()
    p.transactionSession = 2
    storeJ.save(p)
  end
  local shopJ2 = shopModule.new(storeJ, 2)
  local secondJ = shopJ2.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 7})
  assertEqual(gridOf(secondJ.shop, GRID_A).boughtNum, 4, "新会话同 sequence 合法再购，不被旧回执吞掉")
  assertEqual(balanceOf(storeJ.load(), COIN), 150, "新会话再次扣费 270-120")
  local replayJ2 = shopJ2.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 7})
  assertEqual(serialize(replayJ2), serialize(secondJ), "同新会话重发返回该会话首次回执")
  assertEqual(balanceOf(storeJ.load(), COIN), 150, "同新会话重发不重复扣费")
  local replayJ1 = shopJ1.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 7})
  assertEqual(serialize(replayJ1), serialize(firstJ), "旧会话回执按旧键取回")
  assertEqual(balanceOf(storeJ.load(), COIN), 150, "旧会话重发不改变现状")
  local fallbackJ2 = shopModule.new(storeJ)
  local replayFallback = fallbackJ2.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 9}, {sequence = 7})
  assertEqual(serialize(replayFallback), serialize(secondJ), "未传 session 读取 transactionSession=2 与显式会话 2 同键")
  local thirdJ = shopJ2.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 8})
  assertEqual(gridOf(thirdJ.shop, GRID_A).boughtNum, 5, "会话 2 买满限购")
  do
    local p = storeJ.load()
    p.transactionSession = 3
    storeJ.save(p)
  end
  local shopJ3 = shopModule.new(storeJ, 3)
  local err = expectRejected(storeJ, function()
    shopJ3.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 7})
  end, "新会话同 sequence 仍受限购约束")
  assertTrue(err:find("限购") ~= nil, "错误需指明限购：" .. err)
  local okJ3 = shopJ3.handlers.BuyShopGoodsReq({gridId = GRID_B, num = 1}, {sequence = 7})
  assertEqual(okJ3.goods[1].itemId, GEM, "失败不留回执，同 sequence 可购买其他商品")
end

-- 场景 K：重启恢复——落盘状态与幂等回执都恢复
do
  local storeK1, shopK1 = newHarness("shop-k")
  local firstK = shopK1.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 1})
  shopK1.handlers.BuyShopGoodsReq({gridId = GRID_NEW, num = 1}, {sequence = 2})
  local storeK2 = profileModule.new_store("shop-k")
  local shopK2 = shopModule.new(storeK2, nil, fixedClock)
  do
    local profile = storeK2.load()
    assertEqual(gridOf(shopOf(profile, 1), GRID_A).boughtNum, 2, "重启后限购计数恢复")
    assertEqual(countByUid(profile, 6004), 5, "重启后奖励恢复")
    assertEqual(balanceOf(profile, COIN), 200, "重启后扣费恢复")
    assertEqual(profile.nextItemUid, 100001, "重启后 nextItemUid 恢复")
    assertEqual(countByUid(profile, 100001), 7, "重启后新建物品堆恢复")
    assertEqual(profile.shopDirty, true, "重启后 shopDirty 保留")
    assertEqual(profile.itemsDirty, true, "重启后 itemsDirty 保留")
  end
  local revisionBefore = storeK2.revision()
  local replayK = shopK2.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 2}, {sequence = 1})
  assertEqual(serialize(replayK), serialize(firstK), "重启后同 sequence 返回首次回执")
  assertEqual(storeK2.revision(), revisionBefore, "重启后重发不推进版本")
  assertEqual(countByUid(storeK2.load(), 6004), 5, "重启后重发不重复发货")
  local thirdK = shopK2.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 3})
  assertEqual(gridOf(thirdK.shop, GRID_A).boughtNum, 3, "重启后新 sequence 可继续购买")
end

-- 场景 L：64 位 UID——分配与已有堆入账都不截断
do
  local storeL, shopL = newHarness("shop-l", {nextItemUid = UID_BIG})
  local rsp = shopL.handlers.BuyShopGoodsReq({gridId = GRID_NEW, num = 1}, {sequence = 1})
  assertEqual(rsp.goods[1].uid, 9007199254740994, "64 位 nextItemUid 分配不截断")
  local profile = storeL.load()
  assertEqual(profile.nextItemUid, 9007199254740994, "64 位 nextItemUid 落盘不截断")
  assertEqual(countByUid(profile, 9007199254740994), 7, "64 位新堆入账")
  local storeL2 = profileModule.new_store("shop-l")
  local shopL2 = shopModule.new(storeL2, nil, fixedClock)
  assertEqual(storeL2.load().nextItemUid, 9007199254740994, "重启后 64 位 nextItemUid 不截断")
  local second = shopL2.handlers.BuyShopGoodsReq({gridId = GRID_NEW, num = 1}, {sequence = 2})
  assertEqual(second.goods[1].uid, 9007199254740994, "同物品再次购买入已有 64 位堆")
  assertEqual(countByUid(storeL2.load(), 9007199254740994), 14, "64 位堆累加")
end
do
  local items = defaultItems()
  items[4] = {itemUid = UID_BIG, uin = 10001, itemId = TOKEN, count = 3, expireStamp = 0}
  local storeL3, shopL3 = newHarness("shop-l3", {items = items})
  local rsp = shopL3.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 1})
  assertEqual(rsp.goods[1].uid, UID_BIG, "回执 uid 为 64 位已有堆不截断")
  assertEqual(countByUid(storeL3.load(), UID_BIG), 5, "64 位已有堆 3+2")
end

-- 场景 M：session 校验与 transactionSession 回落
do
  local storeM = newHarness("shop-m")
  local badSessions = {0, -2, 1.5, "2", true}
  for index, bad in ipairs(badSessions) do
    local err = expectRejected(storeM, function()
      return shopModule.new(storeM, bad)
    end, "非法 session " .. tostring(bad) .. " 拒绝")
    if index == 1 then
      assertTrue(err:find("session") ~= nil, "错误需指明 session：" .. err)
    end
  end
  do
    local p = storeM.load()
    p.transactionSession = 0
    storeM.save(p)
  end
  expectRejected(storeM, function()
    return shopModule.new(storeM)
  end, "存档 transactionSession 非正整数拒绝而不是猜")
  do
    local p = storeM.load()
    p.transactionSession = 4
    storeM.save(p)
  end
  local implicit = shopModule.new(storeM, nil, fixedClock)
  local firstM = implicit.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 1})
  local explicit = shopModule.new(storeM, 4, fixedClock)
  local replayM = explicit.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = 1})
  assertEqual(serialize(replayM), serialize(firstM), "读取的会话 4 与显式会话 4 同键")
end

-- 场景 N：缺 sequence 必须明确报错
do
  local storeN, shopN = newHarness("shop-n")
  local err = expectRejected(storeN, function()
    shopN.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, nil)
  end, "缺失 head 拒绝")
  assertTrue(err:find("sequence") ~= nil, "错误需指明 sequence：" .. err)
  expectRejected(storeN, function()
    shopN.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {})
  end, "缺失 head.sequence 拒绝")
  expectRejected(storeN, function()
    shopN.handlers.BuyShopGoodsReq({gridId = GRID_A, num = 1}, {sequence = ""})
  end, "空 sequence 拒绝")
  assertEqual(balanceOf(storeN.load(), COIN), 270, "缺 sequence 不产生扣费")
end

print("OFFLINE_SHOP_LUA_OK")
