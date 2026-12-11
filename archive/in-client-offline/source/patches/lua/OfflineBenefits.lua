local M = {}

local MONTH_PRODUCT_ID = 25000101
local MONTH_CARD_TYPE = 1
local MONTH_PRODUCT_TYPE = 2
local MONTH_SHELF_AREA = 2
local MONTH_RENEW_THRESHOLD = 62
local MONTH_DURATION_DAYS = 31
local FIRST_GIFT_ID = 27000100
local DAILY_GIFT_ID = 27000502
local SOURCE_CRYSTAL = 21000002
local OPAL = 21000001
local TUPLE_TYPE_ITEM = 1

local function dayIndex(timestamp)
  if type(timestamp) ~= "number" or timestamp ~= timestamp or timestamp == math.huge or timestamp == -math.huge then
    error("权益时间戳无效：" .. tostring(timestamp))
  end
  return math.floor((timestamp + 10800) / 86400)
end

function M.new(store, session, helpers, clock)
  if type(store) ~= "table" or type(store.load) ~= "function"
      or type(store.save) ~= "function" or type(store.settle_once) ~= "function" then
    error("OfflineBenefits 需要带事务的存档 store")
  end
  if type(session) ~= "number" or session % 1 ~= 0 or session < 1 then
    error("权益会话 session 无效")
  end
  if type(helpers) ~= "table" or type(helpers.clone) ~= "function"
      or type(helpers.grantReward) ~= "function" or type(helpers.requireConfig) ~= "function" then
    error("OfflineBenefits 缺少物品发放接口")
  end
  if clock ~= nil and type(clock) ~= "function" then
    error("权益 clock 必须是函数")
  end
  local now = clock or os.time
  local clone = helpers.clone
  local grantReward = helpers.grantReward
  local requireConfig = helpers.requireConfig
  local benefits = {}

  local function requireSequence(head)
    local sequence = type(head) == "table" and head.sequence or nil
    if sequence == nil or tostring(sequence) == "" then
      error("权益请求缺少 sequence")
    end
    return tostring(sequence)
  end

  local function ensureState(profile)
    local current = profile.localPurchase
    if not current or current.localSimulation ~= true or current.localFree ~= true then
      error("本地权益存档缺少本地免费标记")
    end
    local changed = false
    for _, field in ipairs({"limitRecord", "monthCardDay", "monthCardReward", "monthCardUntil", "monthRewardDays", "claims", "gifts"}) do
      if current[field] == nil then
        current[field] = {}
        changed = true
      end
    end
    return current, changed
  end

  local function ensureFirstGift(profile)
    local current = profile.localPurchase
    if not current.isBought or current.gifts[FIRST_GIFT_ID] then
      return false
    end
    local settledAt = now()
    for _, claim in pairs(current.claims) do
      if type(claim) == "table" and type(claim.settledAt) == "number" then
        settledAt = math.min(settledAt, claim.settledAt)
      end
    end
    current.gifts[FIRST_GIFT_ID] = {
      giftId = FIRST_GIFT_ID,
      getStamp = settledAt,
      rewards = {},
      boughtNum = 1,
    }
    return true
  end

  local function syncState(profile)
    local current, changed = ensureState(profile)
    local today = dayIndex(now())
    for cardType, remaining in pairs(current.monthCardDay) do
      if current.monthCardUntil[cardType] == nil and remaining > 0 then
        current.monthCardUntil[cardType] = today + remaining
        changed = true
      end
    end
    for cardType, expiry in pairs(current.monthCardUntil) do
      if type(expiry) ~= "number" or expiry % 1 ~= 0 then
        error("月卡到期日无效：" .. tostring(cardType))
      end
      local remaining = math.max(0, expiry - today)
      if current.monthCardDay[cardType] ~= remaining then
        current.monthCardDay[cardType] = remaining
        changed = true
      end
      local claimed = current.monthRewardDays[cardType] == today
      if current.monthCardReward[cardType] ~= claimed then
        current.monthCardReward[cardType] = claimed
        changed = true
      end
    end
    if ensureFirstGift(profile) then
      changed = true
    end
    return current, changed
  end

  local function syncTime()
    local profile = store.load()
    local current, changed = syncState(profile)
    if changed then
      store.save(profile)
    end
    return current
  end

  local function monthConfig()
    local config = requireConfig(MONTH_PRODUCT_ID, "BasePayProduct")
    if config.type ~= MONTH_PRODUCT_TYPE or config.month_card_type ~= MONTH_CARD_TYPE
        or config.shop_group ~= 2 or config.banner_group ~= MONTH_SHELF_AREA then
      error("月卡商品配置不符")
    end
    if type(config.price) ~= "number" or config.price <= 0
        or config.sell_limit_type ~= 5 or config.sell_limit_max ~= MONTH_RENEW_THRESHOLD then
      error("月卡价格或续购配置不符")
    end
    if type(config.sell_level) ~= "table" or #config.sell_level ~= 2 then
      error("月卡缺少等级范围")
    end
    if (config.first_diamond or 0) ~= 0 or (config.first_bindDiamond or 0) ~= 0 then
      error("月卡包含尚未核对的首购奖励")
    end
    if type(config.day_rewards) ~= "table" then
      error("月卡缺少每日奖励")
    end
    return config
  end

  local function grantTuples(profile, rewards, texts, limited)
    for _, text in ipairs(texts or {}) do
      local tupleType, itemId, count = tostring(text):match("^(%d+):(%d+):(%d+)$")
      if not tupleType then
        error("权益奖励格式无效：" .. tostring(text))
      end
      tupleType = tonumber(tupleType)
      itemId = tonumber(itemId)
      count = tonumber(count)
      if tupleType ~= TUPLE_TYPE_ITEM or count < 1 then
        error("权益奖励类型或数量无效：" .. tostring(text))
      end
      local itemConfig = requireConfig(itemId, "BaseItem")
      local previousUid
      if limited then
        for _, item in ipairs(profile.items or {}) do
          if item.itemId == itemId then
            previousUid = item.itemUid
            break
          end
        end
      end
      grantReward(profile, rewards, itemId, count)
      if limited and previousUid == nil and type(itemConfig.limitTime) == "string" then
        local days = itemConfig.limitTime:match("^(%d+)D$")
        if days then
          local uid = rewards[#rewards].uid
          for _, item in ipairs(profile.items) do
            if item.itemUid == uid then
              item.expireStamp = now() + tonumber(days) * 86400
              break
            end
          end
        end
      end
    end
  end

  local function applyMonthPurchase(profile)
    local config = monthConfig()
    local level = profile.actor.level or 1
    if level < config.sell_level[1] or level > config.sell_level[2] then
      error("等级不满足月卡要求")
    end
    local current = profile.localPurchase
    local remaining = current.monthCardDay[MONTH_CARD_TYPE] or 0
    if remaining > MONTH_RENEW_THRESHOLD then
      error("月卡剩余时间超过续购门槛，暂不能续购")
    end
    local rewards = {}
    grantTuples(profile, rewards, config.rewards)
    grantReward(profile, rewards, OPAL, (config.bindDiamond or 0) + (config.extra_bindDiamond or 0))
    grantReward(profile, rewards, SOURCE_CRYSTAL, (config.diamond or 0) + (config.extra_diamond or 0))
    remaining = remaining + MONTH_DURATION_DAYS
    current.monthCardUntil[MONTH_CARD_TYPE] = dayIndex(now()) + remaining
    current.monthCardDay[MONTH_CARD_TYPE] = remaining
    current.monthCardReward[MONTH_CARD_TYPE] = current.monthRewardDays[MONTH_CARD_TYPE] == dayIndex(now())
    current.limitRecord[MONTH_PRODUCT_ID] = (current.limitRecord[MONTH_PRODUCT_ID] or 0) + 1
    current.isBought = true
    current.claims[MONTH_PRODUCT_ID] = {productId = MONTH_PRODUCT_ID, localFree = true, settledAt = now()}
    profile.itemsDirty = true
    ensureFirstGift(profile)
    return {
      reward = rewards,
      monthCardDay = clone(current.monthCardDay),
      limitRecord = clone(current.limitRecord),
      isBought = current.isBought,
    }
  end

  local function giftConfig()
    local config = requireConfig(FIRST_GIFT_ID, "BaseGift")
    if config.type ~= 1 or type(config.gift_reward_ids) ~= "table" or #config.gift_reward_ids ~= 3 then
      error("首充馈礼配置不符")
    end
    return config
  end

  local function firstGiftState(profile)
    local current = profile.localPurchase
    if not current.isBought then
      return nil
    end
    local gift = current.gifts[FIRST_GIFT_ID]
    if not gift then
      error("首充馈礼状态缺失")
    end
    return gift
  end

  local function hasReward(gift, rewardId)
    for _, id in ipairs(gift.rewards) do
      if id == rewardId then
        return true
      end
    end
    return false
  end

  local function nextGiftReward(profile)
    local gift = firstGiftState(profile)
    if not gift then
      return nil
    end
    local elapsed = dayIndex(now()) - dayIndex(gift.getStamp)
    for _, rewardId in ipairs(giftConfig().gift_reward_ids) do
      local config = requireConfig(rewardId, "BaseGiftReward")
      if type(config.days_limit) ~= "number" and config.days_limit ~= nil then
        error("首充奖励日界配置无效：" .. tostring(rewardId))
      end
      if not hasReward(gift, rewardId) and elapsed >= (config.days_limit or 0)
          and (config.pre == nil or hasReward(gift, config.pre)) then
        return rewardId
      end
    end
    return nil
  end

  local availableGifts

  local function consumeItem(profile, itemId, count)
    requireConfig(itemId, "BaseItem")
    local total = 0
    for _, item in ipairs(profile.items or {}) do
      if item.itemId == itemId then
        total = total + (item.count or 0)
      end
    end
    if total < count then
      error("礼包货币不足：" .. tostring(itemId) .. "，需要 " .. tostring(count))
    end
    local remaining = count
    for _, item in ipairs(profile.items) do
      if item.itemId == itemId and remaining > 0 then
        local taken = math.min(item.count or 0, remaining)
        item.count = item.count - taken
        remaining = remaining - taken
      end
    end
  end

  local function applyNormalGift(profile, giftId)
    local config = requireConfig(giftId, "BaseGift")
    if config.type ~= 2 then
      error("仅支持普通物品赠礼：" .. tostring(giftId))
    end
    if (config.sell_limit_type ~= 1 and config.sell_limit_type ~= 4) or config.sell_limit_max ~= 1 then
      error("赠礼限购规则尚未核对：" .. tostring(giftId))
    end
    local condition = type(config.condition) == "table" and config.condition[1]
    local requiredLevel = type(condition) == "string" and condition:match("^70020100:(%d+)$")
    if not requiredLevel then
      error("赠礼等级条件无效：" .. tostring(giftId))
    end
    if (profile.actor.level or 1) < tonumber(requiredLevel) then
      error("等级不满足赠礼要求：" .. tostring(giftId))
    end
    local current = profile.localPurchase
    if config.pre and not current.gifts[config.pre] then
      error("前置赠礼尚未领取：" .. tostring(config.pre))
    end
    local today = dayIndex(now())
    local gift = current.gifts[giftId]
    if config.sell_limit_type == 4 and gift then
      error("赠礼已领取，不能重复领取：" .. tostring(giftId))
    end
    if config.sell_limit_type == 1 and gift and gift.lastClaimDay == today then
      error("今日赠礼已领取：" .. tostring(giftId))
    end
    for _, text in ipairs(config.cost or {}) do
      local tupleType, itemId, count = tostring(text):match("^(%d+):(%d+):(%d+)$")
      if not tupleType or tonumber(tupleType) ~= 1 then
        error("赠礼消耗类型无效：" .. tostring(text))
      end
      consumeItem(profile, tonumber(itemId), tonumber(count))
    end
    if not gift then
      gift = {giftId = giftId, getStamp = now(), rewards = {}, boughtNum = 0}
      current.gifts[giftId] = gift
    end
    gift.getStamp = now()
    gift.boughtNum = (gift.boughtNum or 0) + 1
    if config.sell_limit_type == 1 then
      gift.lastClaimDay = today
    end
    local items = {}
    grantTuples(profile, items, config.rewards)
    local goods = {}
    for _, item in ipairs(items) do
      table.insert(goods, {item = item, changeItem = {}, isNew = true})
    end
    profile.itemsDirty = true
    local gifts, canRewards = availableGifts(profile)
    return {gifts = gifts, goods = goods, canRewards = canRewards}
  end

  availableGifts = function(profile)
    local first = firstGiftState(profile)
    local result = first and {clone(first)} or {}
    for giftId, gift in pairs(profile.localPurchase.gifts) do
      if giftId ~= FIRST_GIFT_ID then
        local config = requireConfig(giftId, "BaseGift")
        if config.sell_limit_type ~= 1 or gift.lastClaimDay == dayIndex(now()) then
          table.insert(result, clone(gift))
        end
      end
    end
    table.sort(result, function(a, b) return a.giftId < b.giftId end)
    local rewards = nextGiftReward(profile)
    return result, rewards and {rewards} or {}
  end

  local function syncGiftCache(profile, gifts)
    if type(ShopData) ~= "table" or type(ShopData.giftInfo) ~= "table" then
      return
    end
    for index = #ShopData.giftInfo, 1, -1 do
      if ShopData.giftInfo[index].giftId == DAILY_GIFT_ID then
        local gift = profile.localPurchase.gifts[DAILY_GIFT_ID]
        if not gift or gift.lastClaimDay ~= dayIndex(now()) then
          table.remove(ShopData.giftInfo, index)
        end
      end
    end
    if type(ShopData.SaveGiftInfo) == "function" then
      ShopData.SaveGiftInfo(gifts)
    end
  end

  function benefits.attach(purchase)
    purchase.sync_time = syncTime
    local initialize = purchase.initialize_profile
    purchase.initialize_profile = function()
      initialize()
      local profile = store.load()
      local current, changed = syncState(profile)
      if changed then
        store.save(profile)
      end
      return current
    end

    local getProducts = purchase.handlers.GetPurchaseProductsReq
    purchase.handlers.GetPurchaseProductsReq = function(msg)
      local response = getProducts(msg)
      for _, productType in ipairs(msg.productTypes) do
        if productType == MONTH_PRODUCT_TYPE then
          monthConfig()
          table.insert(response.list, 1, {
            id = MONTH_PRODUCT_ID,
            productType = MONTH_PRODUCT_TYPE,
            endStamp = -1,
            shelfArea = MONTH_SHELF_AREA,
            newTag = false,
          })
          break
        end
      end
      return response
    end

    local getPurchase = purchase.handlers.PurchaseGetReq
    purchase.handlers.PurchaseGetReq = function(msg)
      syncTime()
      return getPurchase(msg)
    end

    local buy = purchase.handlers.PurchaseBuyReq
    purchase.handlers.PurchaseBuyReq = function(msg, head)
      if type(msg) ~= "table" or msg.id ~= MONTH_PRODUCT_ID then
        return buy(msg, head)
      end
      monthConfig()
      local key = "purchase:PurchaseBuyReq:" .. session .. ":" .. requireSequence(head)
      local _, response = store.settle_once(key, function(profile)
        syncState(profile)
        return applyMonthPurchase(profile)
      end)
      return response
    end

    purchase.handlers.GetGiftInfoReq = function(_msg)
      syncTime()
      local profile = store.load()
      local gifts, canRewards = availableGifts(profile)
      syncGiftCache(profile, gifts)
      return {gifts = gifts, canRewards = canRewards}
    end

    purchase.handlers.BuyGiftReq = function(msg, head)
      if type(msg) ~= "table" or type(msg.giftId) ~= "number" or msg.giftId % 1 ~= 0 then
        error("赠礼请求 giftId 无效")
      end
      local key = "purchase:BuyGiftReq:" .. session .. ":" .. requireSequence(head)
      local _, response = store.settle_once(key, function(profile)
        syncState(profile)
        return applyNormalGift(profile, msg.giftId)
      end)
      return response
    end

    purchase.handlers.GetGiftRewardReq = function(msg, head)
      if type(msg) ~= "table" or msg.gitfId ~= FIRST_GIFT_ID then
        error("不支持的首充馈礼：" .. tostring(type(msg) == "table" and msg.gitfId))
      end
      if type(msg.stepId) ~= "number" or msg.stepId ~= 0 then
        error("首充馈礼仅支持原客户端 stepId=0")
      end
      giftConfig()
      local key = "purchase:GetGiftRewardReq:" .. session .. ":" .. requireSequence(head)
      local _, response = store.settle_once(key, function(profile)
        syncState(profile)
        local rewardId = nextGiftReward(profile)
        if not rewardId then
          error("没有可领取的首充奖励")
        end
        local config = requireConfig(rewardId, "BaseGiftReward")
        local gift = firstGiftState(profile)
        local goods = {}
        local items = {}
        grantTuples(profile, items, config.rewards)
        for _, item in ipairs(items) do
          table.insert(goods, {item = item, changeItem = {}, isNew = true})
        end
        table.insert(gift.rewards, rewardId)
        profile.itemsDirty = true
        local gifts, canRewards = availableGifts(profile)
        return {goods = goods, gifts = gifts, canRewards = canRewards}
      end)
      return response
    end

    purchase.handlers.MonthCardDailyRewardReq = function(msg, head)
      if type(msg) ~= "table" or msg.cardType ~= MONTH_CARD_TYPE then
        error("不支持的月卡类型：" .. tostring(type(msg) == "table" and msg.cardType))
      end
      monthConfig()
      local key = "purchase:MonthCardDailyRewardReq:" .. session .. ":" .. requireSequence(head)
      local _, response = store.settle_once(key, function(profile)
        local current = syncState(profile)
        if (current.monthCardDay[MONTH_CARD_TYPE] or 0) <= 0 then
          error("月卡未生效，不能领取每日奖励")
        end
        local today = dayIndex(now())
        if current.monthRewardDays[MONTH_CARD_TYPE] == today then
          error("今日月卡奖励已领取")
        end
        local config = monthConfig()
        local rewards = {}
        grantReward(profile, rewards, OPAL, config.day_bindDiamond or 0)
        grantTuples(profile, rewards, config.day_rewards, true)
        grantReward(profile, rewards, SOURCE_CRYSTAL, config.day_diamond or 0)
        current.monthRewardDays[MONTH_CARD_TYPE] = today
        current.monthCardReward[MONTH_CARD_TYPE] = true
        profile.itemsDirty = true
        return {reward = rewards, monthCardReward = clone(current.monthCardReward)}
      end)
      return response
    end
  end

  return benefits
end

return M
