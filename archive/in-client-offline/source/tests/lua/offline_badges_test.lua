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

-- 与真实 GlobalConst.lua 一致：金币道具 id
COMMON_ITEM_ID = {GAME_COIN = 21000003}

local COIN = 21000003
local EXP_100 = 21010101
local EXP_300 = 21010102
local EXP_600 = 21010103
local EXP_1000 = 21010104
local MISC_ITEM = 21000004
local CARD_A = 90000001
local CARD_B = 90000002
local UID_BIG_ITEM = 9007199254740995
local UID_BIG_BADGE = 9007199254740993

local HP, MAX_HP, ATK, DEF = 40000101, 40000102, 40000103, 40000104
local CRT, BLK, EVA, CRT_INT, BLK_INT = 40000201, 40000202, 40000203, 40000204, 40000205

local BADGE_T1A = 21080011
local BADGE_T2A = 21080012
local BADGE_T3A = 21080013
local BADGE_T1B = 21080021
local BADGE_GHOST = 21999999

-- 最小合成 TableData（结构对齐真实配置；BaseBadgeAttribute/BaseBadgeLevelUp/BaseItem
-- 行值取自真实 134405 配置，BaseAttribute 权重与真实一致）
local baseCard = {
  [CARD_A] = {
    id = CARD_A, grow_model_id = 80000001, grow_cost_model_id = 80000002,
    quality_max = 1, fashion_id = 70000001,
    max_hp = 1000, atk = 100, def = 50, crt = 200, blk = 100,
    eva = 0, crt_int = 0, blk_int = 0,
  },
  [CARD_B] = {
    id = CARD_B, grow_model_id = 80000001, grow_cost_model_id = 80000002,
    quality_max = 1, fashion_id = 70000001,
    max_hp = 1000, atk = 100, def = 50, crt = 200, blk = 100,
    eva = 0, crt_int = 0, blk_int = 0,
  },
}

local baseCardLevelUp = {
  [80000001001] = {id = 80000001001, level_show = 1, add_attr = {}},
}

local baseCardQualityUp = {
  [90000001000] = {id = 90000001000, card_level_max = 5, card_level_max_show = 3, add_attr = {}},
  [90000002000] = {id = 90000002000, card_level_max = 5, card_level_max_show = 3, add_attr = {}},
}

local baseFixed = {
  [70010036] = {id = 70010036, array_value = "21010104|21010103|21010102|21010101"},
}

-- 真实 BaseItem：徽章经验道具 type=105，effect_value 为单值经验
local baseItem = {
  [COIN] = {id = COIN, type = 3},
  [EXP_100] = {id = EXP_100, type = 105, effect_value = "100"},
  [EXP_300] = {id = EXP_300, type = 105, effect_value = "300"},
  [EXP_600] = {id = EXP_600, type = 105, effect_value = "600"},
  [EXP_1000] = {id = EXP_1000, type = 105, effect_value = "1000"},
  [MISC_ITEM] = {id = MISC_ITEM, type = 4},
}

-- 真实 BaseBadgeAttribute 行：value="addType:attrId:value"，value_add 为每级增量
local baseBadgeAttribute = {
  [40005001] = {id = 40005001, type = 1, value = "1:40000103:22", value_add = 7, show_type = 1},
  [40005002] = {id = 40005002, type = 2, value = "1:40000104:19", value_add = 6, show_type = 1},
  [40005003] = {id = 40005003, type = 3, value = "1:40000102:193", value_add = 61, show_type = 1},
  [40005101] = {id = 40005101, type = 1, value = "1:40000103:10", show_type = 1},
  [40005102] = {id = 40005102, type = 2, value = "1:40000104:9", show_type = 1},
  [40005103] = {id = 40005103, type = 3, value = "1:40000102:88", show_type = 1},
  [40005304] = {id = 40005304, type = 4, value = "2:40000103:160", value_add = 130, show_type = 2},
}

local VICE_POOL = {"40005101:100", "40005102:100", "40005103:100", "40005304:100"}

local baseBadge = {
  [BADGE_T1A] = {
    id = BADGE_T1A, type = 1, star = 1,
    main_attribute = {"40005001:100"}, vice_attribute = VICE_POOL,
    vice_initial_num = 1, level_max = 6, grow_model_id = 40004001,
    suit_group_id = 40008001,
  },
  [BADGE_T2A] = {
    id = BADGE_T2A, type = 2, star = 1,
    main_attribute = {"40005002:100"}, vice_attribute = VICE_POOL,
    vice_initial_num = 1, level_max = 6, grow_model_id = 40004001,
    suit_group_id = 40008001,
  },
  [BADGE_T3A] = {
    id = BADGE_T3A, type = 3, star = 1,
    main_attribute = {"40005003:100"}, vice_attribute = VICE_POOL,
    vice_initial_num = 1, level_max = 6, grow_model_id = 40004001,
    suit_group_id = 40008001,
  },
  [BADGE_T1B] = {
    id = BADGE_T1B, type = 1, star = 2,
    main_attribute = {"40005001:100"}, vice_attribute = VICE_POOL,
    vice_initial_num = 1, level_max = 8, grow_model_id = 40004002,
    suit_group_id = 40008002,
  },
}

-- 真实 BaseBadgeLevelUp：id = grow_model_id*1000 + level，next_exp=0 为满级行
local baseBadgeLevelUp = {
  [40004001000] = {id = 40004001000, next_exp = 150, cost_money = 1, vice_type = 0},
  [40004001001] = {id = 40004001001, next_exp = 210, cost_money = 1, vice_type = 0},
  [40004001002] = {id = 40004001002, next_exp = 295, cost_money = 1, vice_type = 1},
  [40004001003] = {id = 40004001003, next_exp = 410, cost_money = 1, vice_type = 0},
  [40004001004] = {id = 40004001004, next_exp = 575, cost_money = 1, vice_type = 1},
  [40004001005] = {id = 40004001005, next_exp = 805, cost_money = 1, vice_type = 0},
  [40004001006] = {id = 40004001006, next_exp = 0, cost_money = 1, vice_type = 1},
  [40004002005] = {id = 40004002005, next_exp = 1290, cost_money = 1, vice_type = 0},
  [40004002006] = {id = 40004002006, next_exp = 1805, cost_money = 1, vice_type = 2},
  [40004002007] = {id = 40004002007, next_exp = 2530, cost_money = 1, vice_type = 0},
  [40004002008] = {id = 40004002008, next_exp = 0, cost_money = 1, vice_type = 2},
}

-- 真实 BaseBadgeSuit/BaseBadgeSuitGroup 结构：equip_num 件同组徽章激活，
-- add_attr 为 "addType:attrId:value" 列表，buff_list 套装无属性
local baseBadgeSuit = {
  [40007001] = {
    id = 40007001, equip_num = 2,
    badge_ids = {BADGE_T1A, BADGE_T2A, BADGE_T3A},
    add_attr = {"2:40000103:1500"},
  },
  [40007002] = {
    id = 40007002, equip_num = 3,
    badge_ids = {BADGE_T1A, BADGE_T2A, BADGE_T3A},
    buff_list = {45400201},
  },
  [40007003] = {
    id = 40007003, equip_num = 2,
    badge_ids = {BADGE_T1B},
    add_attr = {"1:40000103:50"},
  },
}

local baseBadgeSuitGroup = {
  [40008001] = {id = 40008001, suit_id = {40007001, 40007002}, sort = 1},
  [40008002] = {id = 40008002, suit_id = {40007003}, sort = 2},
}

local baseAttribute = {
  [HP] = {id = HP, name = "hp", power = 0},
  [MAX_HP] = {id = MAX_HP, name = "max_hp", power = 3333},
  [ATK] = {id = ATK, name = "atk", power = 10000},
  [DEF] = {id = DEF, name = "def", power = 16667},
  [CRT] = {id = CRT, name = "crt", power = 1000},
  [BLK] = {id = BLK, name = "blk", power = 1000},
  [EVA] = {id = EVA, name = "eva", power = 0},
  [CRT_INT] = {id = CRT_INT, name = "crt_int", power = 500},
  [BLK_INT] = {id = BLK_INT, name = "blk_int", power = 500},
}

local configTables = {
  BaseCard = baseCard,
  BaseCardLevelUp = baseCardLevelUp,
  BaseCardQualityUp = baseCardQualityUp,
  BaseFixed = baseFixed,
  BaseItem = baseItem,
  BaseBadge = baseBadge,
  BaseBadgeAttribute = baseBadgeAttribute,
  BaseBadgeLevelUp = baseBadgeLevelUp,
  BaseBadgeSuit = baseBadgeSuit,
  BaseBadgeSuitGroup = baseBadgeSuitGroup,
  BaseAttribute = baseAttribute,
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

-- 按真实 CardData.CalculatorCardAttr 卡牌路径结构实现的测试 stub（与
-- offline_growth_test.lua 同一版本）：基础值 + 升级/突破 add_attr，
-- 徽章 attrId:initValue:extraRatio 先 ceil 百分比再加 init，末尾 hp = max_hp。
CardData = {}
local calculatorCalls = {}

local function splitText(text)
  local parts = {}
  for token in string.gmatch(text, "[^:]+") do table.insert(parts, token) end
  return parts
end

local function parseAddAttr(list)
  local result = {}
  for _, entry in ipairs(list or {}) do
    local parts = splitText(entry)
    local addType, attrId, raw = tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3])
    if addType and attrId and raw then
      local slot = result[attrId] or {value = 0, valuePer = 0}
      if addType == 1 then
        slot.value = slot.value + raw
      elseif addType == 2 then
        slot.valuePer = slot.valuePer + raw
      end
      result[attrId] = slot
    end
  end
  return result
end

function CardData.CalculatorCardAttr(cardData, _params)
  local hasBadge = type(cardData.badgeAttributes) == "table" and #cardData.badgeAttributes > 0
  table.insert(calculatorCalls, {hasBadge = hasBadge})
  local id = cardData.cardId or cardData.id
  local baseConfig = TableData.GetConfig(id, "BaseCard")
  if not baseConfig then error("stub 缺少 BaseCard：" .. tostring(id)) end
  local levelConfig = TableData.GetConfig(baseConfig.grow_model_id * 1000 + cardData.level, "BaseCardLevelUp")
  local qualityConfig = TableData.GetConfig(id * 1000 + (cardData.quality or 0), "BaseCardQualityUp")
  local levelAdd = parseAddAttr(levelConfig and levelConfig.add_attr)
  local qualityAdd = parseAddAttr(qualityConfig and qualityConfig.add_attr)
  local attributes = {}
  for _, row in pairs(TableData.GetTable("BaseAttribute")) do
    if row.id ~= HP then
      local value = (baseConfig[row.name] or 0)
        + (levelAdd[row.id] and levelAdd[row.id].value or 0)
        + (qualityAdd[row.id] and qualityAdd[row.id].value or 0)
      local per = (levelAdd[row.id] and levelAdd[row.id].valuePer or 0)
        + (qualityAdd[row.id] and qualityAdd[row.id].valuePer or 0)
      if per ~= 0 then
        attributes[row.id] = math.ceil(value * (10000 + per) / 10000)
      else
        attributes[row.id] = value
      end
    end
  end
  local badge = cardData.badgeAttributes
  if type(badge) == "table" and #badge > 0 then
    for _, entry in ipairs(badge) do
      local parts = splitText(entry)
      if #parts == 3 then
        local attrId = tonumber(parts[1])
        local initValue = tonumber(parts[2])
        local perValue = tonumber(parts[3])
        if attrId then
          attributes[attrId] = attributes[attrId] or 0
          if perValue and perValue ~= 0 then
            attributes[attrId] = math.ceil(attributes[attrId] * (10000 + perValue) / 10000)
          end
          if initValue and initValue ~= 0 then
            attributes[attrId] = attributes[attrId] + initValue
          end
        end
      end
    end
  end
  attributes[HP] = attributes[MAX_HP]
  return attributes
end

local profileModule = require("OfflineProfile")
local badgesModule = require("OfflineBadges")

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

local function expectedPower(attrs)
  local total = 0
  for attrId, value in pairs(attrs) do
    total = total + value * baseAttribute[attrId].power
  end
  return math.floor(total / 10000)
end

local function normalizeUid(value)
  if type(value) == "number" then
    local integer = math.tointeger(value)
    return integer and string.format("%d", integer) or nil
  end
  if type(value) == "string" then
    return value:match("^(%d+)$")
  end
  return nil
end

local function findBadgeIn(profile, uid)
  local wanted = normalizeUid(uid)
  for _, badge in ipairs(profile.badges or {}) do
    if normalizeUid(badge.badgeUid) == wanted then return badge end
  end
  return nil
end

local function findCardIn(profile, cardId)
  for _, card in ipairs(profile.cardList or {}) do
    if card.cardId == cardId then return card end
  end
  return nil
end

local function itemCount(profile, uid)
  for _, item in ipairs(profile.items or {}) do
    if normalizeUid(item.itemUid) == normalizeUid(uid) then return item.count end
  end
  return nil
end

local function makeCard(cardUid, cardId)
  return {
    cardUid = cardUid, uin = 10001, cardId = cardId,
    level = 1, quality = 0, grade = 0, exp = 0, power = 0,
    skill2Level = {}, gradeUpSkills = {}, attributes = {},
    fashionId = 70000001, ownFashionIds = {},
    wearBadgeUids = {}, badgeSuitIds = {}, badgeAttributes = {}, badgeId2Levels = {},
    focus = false, handBookReward = false,
  }
end

local function makeBadge(uid, badgeId, level, mainAttribute, viceAttributes, attributeLevels)
  return {
    uin = 10001, badgeUid = uid, badgeId = badgeId,
    level = level, exp = 0,
    mainAttribute = mainAttribute,
    viceAttributes = viceAttributes,
    attributeLevels = attributeLevels,
    wearCardId = 0, locked = false, isNew = false, costGold = 0,
  }
end

local function defaultBadges()
  return {
    makeBadge(8001, BADGE_T1A, 1, 40005001, {40005101}, {[40005001] = 1, [40005101] = 0}),
    makeBadge(8002, BADGE_T2A, 1, 40005002, {40005102}, {[40005002] = 1, [40005102] = 0}),
    makeBadge(8003, BADGE_T3A, 1, 40005003, {40005103}, {[40005003] = 1, [40005103] = 0}),
    makeBadge(8004, BADGE_T1B, 5, 40005001, {40005101}, {[40005001] = 5, [40005101] = 0}),
    makeBadge(8006, BADGE_T1A, 6, 40005001, {40005101, 40005102, 40005103, 40005304},
      {[40005001] = 6, [40005101] = 0, [40005102] = 1, [40005103] = 2, [40005304] = 3}),
    makeBadge(8007, BADGE_T1A, 3, 40005001, {40005304}, {[40005001] = 3, [40005304] = 2}),
    makeBadge(UID_BIG_BADGE, BADGE_T1A, 1, 40005001, {40005101}, {["40005001"] = 1, ["40005101"] = 0}),
    makeBadge(8009, BADGE_GHOST, 1, 40005001, {40005101}, {[40005001] = 1, [40005101] = 0}),
  }
end

local function defaultItems()
  return {
    {itemUid = 5001, uin = 10001, itemId = COIN, count = 1000000, expireStamp = 0},
    {itemUid = 5002, uin = 10001, itemId = EXP_100, count = 300, expireStamp = 0},
    {itemUid = 5003, uin = 10001, itemId = EXP_1000, count = 10, expireStamp = 0},
    {itemUid = 5004, uin = 10001, itemId = EXP_300, count = 5, expireStamp = 0},
    {itemUid = 5005, uin = 10001, itemId = MISC_ITEM, count = 5, expireStamp = 0},
    {itemUid = 5006, uin = 10001, itemId = EXP_600, count = 3, expireStamp = 0},
    {itemUid = UID_BIG_ITEM, uin = 10001, itemId = EXP_100, count = 80, expireStamp = 0},
  }
end

local function newHarness(slot, options)
  options = options or {}
  local store = profileModule.new_store(slot)
  store.save({
    actor = {uin = 10001, name = "单机玩家", level = 1, exp = 0},
    items = options.items or defaultItems(),
    cardList = options.cards or {makeCard(1, CARD_A), makeCard(2, CARD_B)},
    badges = options.badges or defaultBadges(),
    teams = {},
    sceneInfos = {},
  })
  return store, badgesModule.new(store, options.session)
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

-- 空卡（1 级 0 突破）属性与战力：floor(sum(attr*BaseAttribute.power)/10000)
local BASE_ATTRS = {
  [HP] = 1000, [MAX_HP] = 1000, [ATK] = 100, [DEF] = 50,
  [CRT] = 200, [BLK] = 100, [EVA] = 0, [CRT_INT] = 0, [BLK_INT] = 0,
}
assertEqual(expectedPower(BASE_ATTRS), 546, "空卡战力公式")

local ALLOWED_BADGE_FIELDS = {
  uin = true, badgeUid = true, badgeId = true, level = true, exp = true,
  mainAttribute = true, viceAttributes = true, attributeLevels = true,
  wearCardId = true, locked = true, isNew = true, costGold = true,
  resetViceAttributeLevels = true,
}

local ALLOWED_CARD_FIELDS = {
  cardUid = true, uin = true, cardId = true, level = true, quality = true,
  grade = true, power = true, exp = true, skill2Level = true, gradeUpSkills = true,
  attributes = true, fashionId = true, ownFashionIds = true, wearBadgeUids = true,
  badgeSuitIds = true, badgeAttributes = true, badgeId2Levels = true,
  focus = true, handBookReward = true,
}

local function assertBadgeInfoShape(info, message)
  assertEqual(type(info), "table", message .. "（badgeInfo 必须是表）")
  for key in pairs(info) do
    assertTrue(ALLOWED_BADGE_FIELDS[key], message .. "（BadgeInfo 出现协议外字段：" .. tostring(key) .. "）")
  end
end

local function assertCardInfoShape(info, message)
  assertEqual(type(info), "table", message .. "（cardInfo 必须是表）")
  for key in pairs(info) do
    assertTrue(ALLOWED_CARD_FIELDS[key], message .. "（CardInfo 出现协议外字段：" .. tostring(key) .. "）")
  end
end

assertEqual(type(badgesModule.new), "function", "OfflineBadges.new 存在")
do
  local _, probe = newHarness("badge-probe")
  local names = {}
  for name in pairs(probe.handlers) do table.insert(names, name) end
  table.sort(names)
  assertEqual(serialize(names), serialize({
    "LevelupBadgeReq", "SetBadgeLockStateReq", "TakeoffBadgeReq", "WearBadgeReq"
  }), "handlers 仅包含四个徽章请求")
end

-- 场景 A：穿戴——WearBadgeRsp 复数字段、徽章/卡双向引用、属性与战力
local storeA, badgesA = newHarness("badge-a")
do
  local archivedSnapshot = {badges = clone(storeA.load().badges)}
  local function getAllBadgesLikeBootstrap(profile)
    if not profile.badgesDirty then
      return archivedSnapshot
    end
    return {badges = profile.badges or {}}
  end
  assertTrue(getAllBadgesLikeBootstrap(storeA.load()) == archivedSnapshot, "写入前读取回落到归档快照")

  calculatorCalls = {}
  local rsp = badgesA.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 1})
  assertEqual(type(rsp.badgeInfos), "table", "WearBadgeRsp.badgeInfos 复数")
  assertEqual(type(rsp.cardInfos), "table", "WearBadgeRsp.cardInfos 复数")
  assertEqual(rsp.badgeInfo, nil, "WearBadgeRsp 不得出现单数 badgeInfo")
  assertEqual(rsp.cardInfo, nil, "WearBadgeRsp 不得出现单数 cardInfo")
  assertEqual(#rsp.badgeInfos, 1, "穿戴一枚返回一条 badgeInfos")
  assertEqual(#rsp.cardInfos, 1, "穿戴一卡返回一条 cardInfos")
  local info = rsp.badgeInfos[1]
  assertBadgeInfoShape(info, "穿戴回执徽章")
  assertEqual(info.badgeUid, 8001, "badgeInfos[1].badgeUid")
  assertEqual(info.wearCardId, CARD_A, "badgeInfos[1].wearCardId 指向卡")
  local cardInfo = rsp.cardInfos[1]
  assertCardInfoShape(cardInfo, "穿戴回执卡")
  assertEqual(cardInfo.cardId, CARD_A, "cardInfos[1].cardId")
  assertEqual(serialize(cardInfo.wearBadgeUids), serialize({8001}), "cardInfos[1].wearBadgeUids")
  assertEqual(serialize(cardInfo.badgeAttributes), serialize({"40000103:39:0"}),
    "badgeAttributes=主属性(22+7*1)+副属性(10)")
  assertEqual(serialize(cardInfo.badgeSuitIds), serialize({}), "单件不激活套装")
  assertEqual(serialize(cardInfo.badgeId2Levels), serialize({[BADGE_T1A] = 1}), "badgeId2Levels")
  assertEqual(cardInfo.attributes[ATK], 100, "下发 attributes 不含徽章")
  assertEqual(serialize(cardInfo.attributes), serialize(BASE_ATTRS), "下发 attributes 与空卡一致")
  assertEqual(cardInfo.power, 585, "战力含徽章 585")
  assertEqual(#calculatorCalls, 2, "属性与战力各算一次")
  assertEqual(calculatorCalls[1].hasBadge, false, "attributes 用无徽章副本")
  assertEqual(calculatorCalls[2].hasBadge, true, "power 用含徽章属性")

  local profile = storeA.load()
  assertEqual(findBadgeIn(profile, 8001).wearCardId, CARD_A, "落盘 badge.wearCardId")
  local card = findCardIn(profile, CARD_A)
  assertEqual(card.power, 585, "落盘战力")
  assertEqual(serialize(card.badgeAttributes), serialize({"40000103:39:0"}), "落盘 badgeAttributes")
  assertEqual(profile.badgesDirty, true, "badgesDirty 置位")
  assertEqual(profile.cardsDirty, true, "cardsDirty 置位")
  assertEqual(profile.itemsDirty, nil, "穿戴不动 itemsDirty")
  assertEqual(profile.badgeSyncKey, 1, "badgeSyncKey 首次为 1")
  assertEqual(profile.cardSyncKey, 1, "cardSyncKey 首次为 1")
  assertTrue(getAllBadgesLikeBootstrap(profile) ~= archivedSnapshot, "badgesDirty 阻止旧快照回放")
  assertEqual(serialize(getAllBadgesLikeBootstrap(profile).badges), serialize(profile.badges),
    "dirty 后返回本地 badges（重登不回放旧数据）")
end

-- 场景 B：套装——2 件激活 add_attr，3 件追加 buff 套装；同类型替换
do
  local second = badgesA.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8002}}, {sequence = 2})
  local cardInfo = second.cardInfos[1]
  assertEqual(serialize(cardInfo.wearBadgeUids), serialize({8001, 8002}), "两件穿戴顺序保持")
  assertEqual(serialize(cardInfo.badgeSuitIds), serialize({40007001}), "2 件激活 40007001")
  assertEqual(serialize(cardInfo.badgeAttributes),
    serialize({"40000103:39:1500", "40000104:34:0"}), "套装百分比并入 badgeAttributes")
  assertEqual(cardInfo.power, 657, "套装后战力 ceil(100*1.15)+39=154 atk")
  assertEqual(second.badgeInfos[1].badgeUid, 8002, "第二件回执")

  local third = badgesA.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8003}}, {sequence = 3})
  local thirdCard = third.cardInfos[1]
  assertEqual(serialize(thirdCard.badgeSuitIds), serialize({40007001, 40007002}),
    "3 件追加 buff 套装 40007002（无属性）")
  assertEqual(serialize(thirdCard.badgeAttributes),
    serialize({"40000102:342:0", "40000103:39:1500", "40000104:34:0"}), "三件 badgeAttributes")
  assertEqual(thirdCard.power, 771, "三件战力 771")
  assertEqual(thirdCard.attributes[MAX_HP], 1000, "下发 attributes 仍不含徽章")
  assertEqual(storeA.load().badgeSyncKey, 3, "badgeSyncKey 单调 +1")
  assertEqual(storeA.load().cardSyncKey, 3, "cardSyncKey 单调 +1")

  -- 同类型替换：B1（type1，5 级，属 40008002 组）顶掉 A1；A2+A3 仍凑满 2 件套装
  local replaced = badgesA.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8004}}, {sequence = 4})
  assertEqual(#replaced.badgeInfos, 2, "替换返回新旧两条徽章信息")
  assertEqual(replaced.badgeInfos[1].badgeUid, 8004, "badgeInfos[1] 新穿戴")
  assertEqual(replaced.badgeInfos[1].wearCardId, CARD_A, "新徽章穿戴在卡上")
  assertEqual(replaced.badgeInfos[2].badgeUid, 8001, "badgeInfos[2] 被替换的旧徽章")
  assertEqual(replaced.badgeInfos[2].wearCardId, 0, "旧徽章已卸下")
  local replacedCard = replaced.cardInfos[1]
  assertEqual(serialize(replacedCard.wearBadgeUids), serialize({8002, 8003, 8004}), "替换后 uid 列表")
  assertEqual(serialize(replacedCard.badgeSuitIds), serialize({40007001}),
    "A2+A3 仍凑满 2 件，套装保留；b1 组 40008002 单件不激活")
  assertEqual(serialize(replacedCard.badgeAttributes),
    serialize({"40000102:342:0", "40000103:67:1500", "40000104:34:0"}),
    "替换后 badgeAttributes（B1 主 22+7*5=57 + 副 10，套装 1500 并入）")
  assertEqual(replacedCard.power, 799, "替换后战力 ceil(100*1.15)+67=182 atk -> 799")
  assertEqual(serialize(replacedCard.badgeId2Levels),
    serialize({[BADGE_T2A] = 1, [BADGE_T3A] = 1, [BADGE_T1B] = 5}), "替换后 badgeId2Levels")
  local profile = storeA.load()
  assertEqual(findBadgeIn(profile, 8001).wearCardId, 0, "旧徽章落盘 wearCardId=0")
  assertEqual(findBadgeIn(profile, 8004).wearCardId, CARD_A, "新徽章落盘 wearCardId")
  assertEqual(profile.badgeSyncKey, 4, "替换 badgeSyncKey +1")
  assertEqual(profile.cardSyncKey, 4, "替换 cardSyncKey +1")

  -- 卸下 A2 后套装件数不足失效
  local off = badgesA.handlers.TakeoffBadgeReq({cardId = CARD_A, badgeUidLst = {8002}}, {sequence = 5})
  assertEqual(serialize(off.cardInfo.badgeSuitIds), serialize({}), "卸下后套装失效")
  assertEqual(serialize(off.cardInfo.badgeAttributes),
    serialize({"40000102:342:0", "40000103:67:0"}), "套装加成移除")
  assertEqual(off.cardInfo.power, 727, "卸下后战力 727")
end

-- 场景 C：换卡——徽章从卡 A 移到卡 B，cardInfos 必须含两张卡
local storeC, badgesC = newHarness("badge-c")
do
  badgesC.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001, 8002}}, {sequence = 1})
  calculatorCalls = {}
  local moved = badgesC.handlers.WearBadgeReq({cardId = CARD_B, badgeUidLst = {8001}}, {sequence = 2})
  assertEqual(#moved.badgeInfos, 1, "换卡移动一条徽章")
  assertEqual(moved.badgeInfos[1].wearCardId, CARD_B, "徽章改穿到卡 B")
  assertEqual(#moved.cardInfos, 2, "换卡必须含两张卡")
  assertEqual(moved.cardInfos[1].cardId, CARD_A, "cardInfos 按 cardId 升序：源卡在前")
  assertEqual(moved.cardInfos[2].cardId, CARD_B, "cardInfos 按 cardId 升序：目标卡在后")
  assertEqual(serialize(moved.cardInfos[1].wearBadgeUids), serialize({8002}), "源卡卸下移动徽章")
  assertEqual(serialize(moved.cardInfos[1].badgeAttributes), serialize({"40000104:34:0"}), "源卡属性重算")
  assertEqual(moved.cardInfos[1].power, 603, "源卡战力 603")
  assertEqual(serialize(moved.cardInfos[2].wearBadgeUids), serialize({8001}), "目标卡穿上")
  assertEqual(moved.cardInfos[2].power, 585, "目标卡战力 585")
  local profile = storeC.load()
  assertEqual(serialize(findCardIn(profile, CARD_A).wearBadgeUids), serialize({8002}), "源卡落盘")
  assertEqual(serialize(findCardIn(profile, CARD_B).wearBadgeUids), serialize({8001}), "目标卡落盘")
  assertEqual(profile.cardSyncKey, 2, "换卡 cardSyncKey +1")
end

-- 场景 D：卸下——TakeoffBadgeRsp 单数字段 badgeInfo（repeated）/cardInfo（单条）
do
  local taken = badgesC.handlers.TakeoffBadgeReq({cardId = CARD_B, badgeUidLst = {8001}}, {sequence = 3})
  assertEqual(taken.badgeInfos, nil, "TakeoffBadgeRsp 不得出现复数 badgeInfos")
  assertEqual(taken.cardInfos, nil, "TakeoffBadgeRsp 不得出现复数 cardInfos")
  assertEqual(type(taken.badgeInfo), "table", "TakeoffBadgeRsp.badgeInfo 为 repeated 列表")
  assertEqual(#taken.badgeInfo, 1, "卸下一枚返回一条 badgeInfo")
  assertBadgeInfoShape(taken.badgeInfo[1], "卸下回执徽章")
  assertEqual(taken.badgeInfo[1].badgeUid, 8001, "badgeInfo[1].badgeUid")
  assertEqual(taken.badgeInfo[1].wearCardId, 0, "卸下后 wearCardId=0")
  assertCardInfoShape(taken.cardInfo, "卸下回执卡（单条）")
  assertEqual(taken.cardInfo.cardId, CARD_B, "cardInfo.cardId")
  assertEqual(serialize(taken.cardInfo.wearBadgeUids), serialize({}), "卸下后卡无徽章")
  assertEqual(serialize(taken.cardInfo.badgeAttributes), serialize({}), "卸下后无徽章属性")
  assertEqual(taken.cardInfo.power, 546, "卸下后战力回空卡")
  local profile = storeC.load()
  assertEqual(findBadgeIn(profile, 8001).wearCardId, 0, "卸下落盘")
  assertEqual(profile.badgeSyncKey, 3, "卸下 badgeSyncKey +1")
  assertEqual(profile.cardSyncKey, 3, "卸下 cardSyncKey +1")

  local errNotWorn = expectRejected(storeC, function()
    badgesC.handlers.TakeoffBadgeReq({cardId = CARD_B, badgeUidLst = {8001}}, {sequence = 4})
  end, "重复卸下拒绝")
  assertTrue(errNotWorn:find("8001") ~= nil, "错误需指明徽章：" .. errNotWorn)
  expectRejected(storeC, function()
    badgesC.handlers.TakeoffBadgeReq({cardId = CARD_B, badgeUidLst = {8002}}, {sequence = 5})
  end, "卸下穿在别的卡上的徽章拒绝")
  expectRejected(storeC, function()
    badgesC.handlers.TakeoffBadgeReq({cardId = 90000099, badgeUidLst = {8002}}, {sequence = 6})
  end, "卸下未知卡牌拒绝")
end

-- 场景 E：锁定——SetBadgeLockStateRsp 直接返回 locked/badgeUid 并保存
local storeE, badgesE = newHarness("badge-e")
do
  local locked = badgesE.handlers.SetBadgeLockStateReq({badgeUid = 8001, locked = true}, {sequence = 1})
  assertEqual(locked.badgeUid, 8001, "Rsp.badgeUid 回显")
  assertEqual(locked.locked, true, "Rsp.locked 回显")
  local allowed = {badgeUid = true, locked = true}
  for key in pairs(locked) do
    assertTrue(allowed[key], "SetBadgeLockStateRsp 出现协议外字段：" .. tostring(key))
  end
  local profile = storeE.load()
  assertEqual(findBadgeIn(profile, 8001).locked, true, "锁定落盘")
  assertEqual(profile.badgesDirty, true, "锁定置 badgesDirty（重登不回放旧状态）")
  assertEqual(profile.badgeSyncKey, 1, "锁定 badgeSyncKey +1")
  assertEqual(profile.cardsDirty, nil, "锁定不动 cardsDirty")
  local unlocked = badgesE.handlers.SetBadgeLockStateReq({badgeUid = 8001, locked = false}, {sequence = 2})
  assertEqual(unlocked.locked, false, "解锁回显")
  assertEqual(findBadgeIn(storeE.load(), 8001).locked, false, "解锁落盘")
  local bigLocked = badgesE.handlers.SetBadgeLockStateReq(
    {badgeUid = "9007199254740993", locked = true}, {sequence = 3})
  assertEqual(bigLocked.badgeUid, 9007199254740993, "64 位字符串 uid 归一为数字回显")
  assertEqual(findBadgeIn(storeE.load(), UID_BIG_BADGE).locked, true, "64 位徽章锁定落盘")
  -- 原客户端锁定仅阻止分解（BadgeDecomposeWindow），不阻止穿戴：锁定徽章仍可穿戴
  local wearLocked = badgesE.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 4})
  assertEqual(wearLocked.badgeInfos[1].wearCardId, CARD_A, "锁定徽章可穿戴（原客户端锁定只影响分解）")
  expectRejected(storeE, function()
    badgesE.handlers.SetBadgeLockStateReq({badgeUid = 999999, locked = true}, {sequence = 5})
  end, "锁定未拥有徽章拒绝")
  expectRejected(storeE, function()
    badgesE.handlers.SetBadgeLockStateReq({badgeUid = 8001}, {sequence = 6})
  end, "缺失 locked 拒绝")
  expectRejected(storeE, function()
    badgesE.handlers.SetBadgeLockStateReq({badgeUid = 8001, locked = "true"}, {sequence = 7})
  end, "字符串 locked 拒绝")
  expectRejected(storeE, function()
    badgesE.handlers.SetBadgeLockStateReq({badgeUid = 8001, locked = 1}, {sequence = 8})
  end, "数字 locked 拒绝")
  expectRejected(storeE, function()
    badgesE.handlers.SetBadgeLockStateReq(nil, {sequence = 9})
  end, "锁定空消息拒绝")
end

-- 场景 F：未穿戴且未跨级时，材料经验及金币仍结算。
local storeF, badgesF = newHarness("badge-f")
do
  calculatorCalls = {}
  local rsp = badgesF.handlers.LevelupBadgeReq(
    {badgeUid = 8001, itemUid2Count = {[5002] = 1}}, {sequence = 1})
  assertEqual(type(rsp.badgeInfo), "table", "LevelupBadgeRsp.badgeInfo 单条")
  assertBadgeInfoShape(rsp.badgeInfo, "升级回执徽章")
  assertEqual(rsp.cardInfo, nil, "未穿戴徽章升级 cardInfo 为空")
  local info = rsp.badgeInfo
  assertEqual(info.badgeUid, 8001, "badgeInfo.badgeUid")
  assertEqual(info.level, 1, "100 经验未到 210 门槛")
  assertEqual(info.exp, 100, "累计 100 经验")
  assertEqual(info.costGold, 100, "costGold=总经验 100×cost_money 1")
  assertEqual(serialize(info.viceAttributes), serialize({40005101}), "已有副属性保留")
  assertEqual(info.attributeLevels[40005001], 1, "主属性等级保持")
  assertEqual(#calculatorCalls, 0, "未穿戴升级不重算卡")
  local profile = storeF.load()
  assertEqual(itemCount(profile, 5002), 299, "按 itemUid 扣 1 个经验道具")
  assertEqual(itemCount(profile, 5001), 999900, "扣金币 100")
  assertEqual(profile.badgesDirty, true, "升级 badgesDirty")
  assertEqual(profile.itemsDirty, true, "升级 itemsDirty")
  assertEqual(profile.cardsDirty, nil, "未穿戴不置 cardsDirty")
  assertEqual(profile.badgeSyncKey, 1, "升级 badgeSyncKey +1")
  assertEqual(profile.cardSyncKey, nil, "未穿戴不动 cardSyncKey")
  assertEqual(findBadgeIn(profile, 8001).exp, 100, "经验已落盘")
end

-- 场景 G：升级（穿戴中）——Rsp 必须带更新后的 cardInfo
local storeG, badgesG = newHarness("badge-g", {badges = {
  makeBadge(8001, BADGE_T1A, 0, 40005001, {40005101}, {[40005001] = 0, [40005101] = 0}),
}})
do
  badgesG.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 1})
  calculatorCalls = {}
  local rsp = badgesG.handlers.LevelupBadgeReq(
    {badgeUid = 8001, itemUid2Count = {[5002] = 2}}, {sequence = 2})
  assertEqual(rsp.badgeInfo.level, 1, "穿戴升级等级")
  assertEqual(type(rsp.cardInfo), "table", "穿戴中升级必须带 cardInfo")
  assertCardInfoShape(rsp.cardInfo, "升级回执卡")
  assertEqual(rsp.cardInfo.cardId, CARD_A, "cardInfo.cardId")
  assertEqual(serialize(rsp.cardInfo.badgeAttributes),
    serialize({"40000103:39:0"}), "升级后 badgeAttributes：主 22+7=29 + 副 10 ATK")
  assertEqual(rsp.cardInfo.power, 585, "升级后战力 585")
  assertEqual(rsp.cardInfo.attributes[ATK], 100, "cardInfo.attributes 不含徽章")
  assertEqual(#calculatorCalls, 2, "穿戴升级重算属性与战力")
  local profile = storeG.load()
  assertEqual(profile.cardsDirty, true, "穿戴升级 cardsDirty")
  assertEqual(profile.cardSyncKey, 2, "cardSyncKey 穿戴 1 + 升级 2")
  assertEqual(profile.badgeSyncKey, 2, "badgeSyncKey 穿戴 1 + 升级 2")
  assertEqual(findCardIn(profile, CARD_A).power, 585, "落盘战力")
end

-- 场景 J：百分比副属性（addType=2）与 ceil 顺序
local storeJ, badgesJ = newHarness("badge-j")
do
  local rsp = badgesJ.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8007}}, {sequence = 1})
  local cardInfo = rsp.cardInfos[1]
  assertEqual(serialize(cardInfo.badgeAttributes), serialize({"40000103:43:420"}),
    "主 22+7*3=43 固定 + 副 (160+130*2)=420 万分比")
  assertEqual(cardInfo.power, 594, "ceil(100*1.042)+43=148 atk -> 594")
end

-- 场景 K：64 位 UID——数字与字符串键、JSON 字符串键 attributeLevels
local storeK, badgesK = newHarness("badge-k", {badges = {
  makeBadge(UID_BIG_BADGE, BADGE_T1A, 0, 40005001, {40005101}, {["40005001"] = 0, ["40005101"] = 0}),
}})
do
  local wearBig = badgesK.handlers.WearBadgeReq(
    {cardId = CARD_A, badgeUidLst = {"9007199254740993"}}, {sequence = 1})
  assertEqual(wearBig.badgeInfos[1].badgeUid, 9007199254740993, "字符串 64 位 uid 归一")
  assertEqual(wearBig.badgeInfos[1].wearCardId, CARD_A, "64 位徽章穿戴")
  local rsp = badgesK.handlers.LevelupBadgeReq(
    {badgeUid = "9007199254740993", itemUid2Count = {["9007199254740995"] = 2}}, {sequence = 2})
  assertEqual(rsp.badgeInfo.level, 1, "64 位 uid 升级")
  assertEqual(rsp.badgeInfo.exp, 50, "64 位 uid 经验余量")
  assertEqual(rsp.badgeInfo.attributeLevels["40005001"], 1, "JSON 字符串键 attributeLevels 原位更新")
  assertEqual(rsp.badgeInfo.attributeLevels[40005001], nil, "不产生重复数字键")
  assertEqual(itemCount(storeK.load(), UID_BIG_ITEM), 78, "字符串键命中 64 位物品堆")
  assertEqual(type(rsp.cardInfo), "table", "64 位徽章穿戴中升级带 cardInfo")
  local numeric = badgesK.handlers.SetBadgeLockStateReq(
    {badgeUid = UID_BIG_BADGE, locked = true}, {sequence = 3})
  assertEqual(numeric.badgeUid, 9007199254740993, "数字 64 位 uid 回显")
end

-- 场景 L：升级失败——材料/金币/配置/满级，全部回滚
local storeL, badgesL = newHarness("badge-l")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5004] = 6}}, {sequence = 1})
end, "材料不足（5 < 6）拒绝")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[999999] = 1}}, {sequence = 2})
end, "未知道具 uid 拒绝")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5005] = 1}}, {sequence = 3})
end, "非徽章经验道具拒绝")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5001] = 1}}, {sequence = 4})
end, "金币 uid 不是经验道具拒绝")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = 8006, itemUid2Count = {[5002] = 1}}, {sequence = 5})
end, "满级（level_max）拒绝")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = 999999, itemUid2Count = {[5002] = 1}}, {sequence = 6})
end, "未知徽章拒绝")
do
  local counts = {0, -5, 1.5, "3"}
  for index, count in ipairs(counts) do
    expectRejected(storeL, function()
      badgesL.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = count}},
        {sequence = 10 + index})
    end, "非法数量 " .. tostring(count) .. " 拒绝")
  end
end
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {}}, {sequence = 20})
end, "空消耗表拒绝")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = 8001}, {sequence = 21})
end, "缺失 itemUid2Count 拒绝")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = "abc", itemUid2Count = {[5002] = 1}}, {sequence = 22})
end, "非数字徽章 uid 拒绝")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq({badgeUid = -8001, itemUid2Count = {[5002] = 1}}, {sequence = 23})
end, "负数徽章 uid 拒绝")
expectRejected(storeL, function()
  badgesL.handlers.LevelupBadgeReq(nil, {sequence = 24})
end, "升级空消息拒绝")
do
  local profile = storeL.load()
  assertEqual(itemCount(profile, 5002), 300, "全部拒绝后材料不变")
  assertEqual(itemCount(profile, 5001), 1000000, "全部拒绝后金币不变")
  assertEqual(findBadgeIn(profile, 8001).level, 1, "全部拒绝后等级不变")
end

-- 金币不足：先校验后扣减，失败全回滚
local poorItems = defaultItems()
poorItems[1].count = 100
local storeL2, badgesL2 = newHarness("badge-l2", {items = poorItems})
expectRejected(storeL2, function()
  badgesL2.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 3}}, {sequence = 1})
end, "金币不足（100 < 300）拒绝")
do
  assertEqual(itemCount(storeL2.load(), 5002), 300, "金币不足材料不扣")
  assertEqual(itemCount(storeL2.load(), 5001), 100, "金币不足金币不动")
end

-- 缺 BaseFixed 70010036 不得猜经验道具集合
do
  local storeL3, badgesL3 = newHarness("badge-l3")
  local originalGetConfig = TableData.GetConfig
  TableData.GetConfig = function(id, tableName)
    if tableName == "BaseFixed" then return nil end
    return originalGetConfig(id, tableName)
  end
  local ok = pcall(function()
    badgesL3.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 3}}, {sequence = 1})
  end)
  TableData.GetConfig = originalGetConfig
  assertEqual(ok, false, "缺 BaseFixed 拒绝而不是猜道具")
  assertEqual(findBadgeIn(storeL3.load(), 8001).level, 1, "缺配置不落盘")
  local retry = badgesL3.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 1}}, {sequence = 1})
  assertEqual(retry.badgeInfo.exp, 100, "恢复配置后同 sequence 可正常结算")
end

-- 场景 M：穿戴非法输入
local storeM, badgesM = newHarness("badge-m")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = 90000099, badgeUidLst = {8001}}, {sequence = 1})
end, "穿戴未知卡牌拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = "90000001", badgeUidLst = {8001}}, {sequence = 2})
end, "字符串 cardId 拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = 90000001.5, badgeUidLst = {8001}}, {sequence = 3})
end, "非整数 cardId 拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {}}, {sequence = 4})
end, "空 badgeUidLst 拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A}, {sequence = 5})
end, "缺失 badgeUidLst 拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001, 8001}}, {sequence = 6})
end, "重复 uid 拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001, "8001"}}, {sequence = 7})
end, "归一后重复 uid 拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001, UID_BIG_BADGE}}, {sequence = 8})
end, "同类型（type1）两枚同穿拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {999999}}, {sequence = 9})
end, "未拥有徽章拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8009}}, {sequence = 10})
end, "缺 BaseBadge 配置拒绝而不是放行")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001.5}}, {sequence = 11})
end, "非整数徽章 uid 拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {"abc"}}, {sequence = 12})
end, "非数字徽章 uid 拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {[2] = 8001}}, {sequence = 13})
end, "稀疏 badgeUidLst 拒绝")
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq(nil, {sequence = 14})
end, "穿戴空消息拒绝")
do
  local ok = badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 15})
  assertEqual(ok.badgeInfos[1].wearCardId, CARD_A, "非法用例后正常穿戴")
end
expectRejected(storeM, function()
  badgesM.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 16})
end, "重复穿戴同一张卡拒绝")
do
  local profile = storeM.load()
  assertEqual(serialize(findCardIn(profile, CARD_A).wearBadgeUids), serialize({8001}), "拒绝后穿戴状态不变")
end

-- 场景 N：缺少 sequence 必须明确报错
do
  local storeN, badgesN = newHarness("badge-n")
  local err = expectRejected(storeN, function()
    badgesN.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, nil)
  end, "穿戴缺失 head 拒绝")
  assertTrue(err:find("sequence") ~= nil, "错误需指明 sequence：" .. err)
  expectRejected(storeN, function()
    badgesN.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {})
  end, "穿戴缺失 head.sequence 拒绝")
  expectRejected(storeN, function()
    badgesN.handlers.TakeoffBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = ""})
  end, "卸下空 sequence 拒绝")
  local errLv = expectRejected(storeN, function()
    badgesN.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 1}}, nil)
  end, "升级缺失 head 拒绝")
  assertTrue(errLv:find("sequence") ~= nil, "升级错误需指明 sequence：" .. errLv)
  local errLock = expectRejected(storeN, function()
    badgesN.handlers.SetBadgeLockStateReq({badgeUid = 8001, locked = true}, {})
  end, "锁定缺失 head.sequence 拒绝")
  assertTrue(errLock:find("sequence") ~= nil, "锁定错误需指明 sequence：" .. errLock)
end

-- 场景 O：幂等——同 seq 返回首次完整回包；跨请求同 seq 不串键
local storeO, badgesO = newHarness("badge-o")
do
  local first = badgesO.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 1}}, {sequence = 9})
  local revisionBefore = storeO.revision()
  local snapshotBefore = serialize(storeO.load())
  local replay = badgesO.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 1}}, {sequence = 9})
  assertEqual(serialize(replay), serialize(first), "同 sequence 重发返回首次完整回执")
  assertEqual(storeO.revision(), revisionBefore, "重发不推进存档版本")
  assertEqual(serialize(storeO.load()), snapshotBefore, "重发不重复扣费")
  local lockSameSeq = badgesO.handlers.SetBadgeLockStateReq({badgeUid = 8001, locked = true}, {sequence = 9})
  assertEqual(lockSameSeq.locked, true, "跨请求同 sequence 不串键（锁定正常结算）")
  local wearSameSeq = badgesO.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 9})
  assertEqual(wearSameSeq.badgeInfos[1].wearCardId, CARD_A, "穿戴同 sequence 独立结算")
  local replayAfter = badgesO.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 1}}, {sequence = 9})
  assertEqual(serialize(replayAfter), serialize(first), "后续变更后重发仍返回首次回执")
  assertEqual(itemCount(storeO.load(), 5002), 299, "升级只扣一次")
end

-- 场景 P：session 参与幂等键——新 session 合法操作可执行
do
  local storeP = profileModule.new_store("badge-p")
  storeP.save({
    actor = {uin = 10001, name = "单机玩家"},
    items = defaultItems(),
    cardList = {makeCard(1, CARD_A)},
    badges = defaultBadges(),
  })
  local bootOne = badgesModule.new(storeP, 1)
  local firstBoot = bootOne.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 1})
  assertEqual(firstBoot.badgeInfos[1].wearCardId, CARD_A, "session=1 首次穿戴")
  local bootTwo = badgesModule.new(storeP, 2)
  local secondBoot = bootTwo.handlers.TakeoffBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 1})
  assertEqual(secondBoot.badgeInfo[1].wearCardId, 0, "不同 session 下同 seq 执行新操作而不是返回旧回执")
  assertEqual(findBadgeIn(storeP.load(), 8001).wearCardId, 0, "新 session 结果落盘")
  local replayBootTwo = bootTwo.handlers.TakeoffBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 1})
  assertEqual(serialize(replayBootTwo), serialize(secondBoot), "同一新 session 重发仍幂等")
  local oldReceipt = bootOne.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 1})
  assertEqual(serialize(oldReceipt), serialize(firstBoot), "旧 session 同 seq 仍命中自己的首次回执")
  assertEqual(findBadgeIn(storeP.load(), 8001).wearCardId, 0, "旧 session 重放不覆盖新 session 结果")

  -- 未传 session 时从 profile.transactionSession 读取，显式 session 优先
  local profileP = storeP.load()
  profileP.transactionSession = 7
  storeP.save(profileP)
  local implied = badgesModule.new(storeP)
  implied.handlers.SetBadgeLockStateReq({badgeUid = 8002, locked = true}, {sequence = 1})
  local explicitSeven = badgesModule.new(storeP, 7)
  local sevenReplay = explicitSeven.handlers.SetBadgeLockStateReq({badgeUid = 8002, locked = false}, {sequence = 1})
  assertEqual(sevenReplay.locked, true, "显式 session=7 与回退解析命中同一幂等键")
  local explicitEight = badgesModule.new(storeP, 8)
  local eightFresh = explicitEight.handlers.SetBadgeLockStateReq({badgeUid = 8002, locked = false}, {sequence = 1})
  assertEqual(eightFresh.locked, false, "显式 session 优先并重新执行")

  for _, bad in ipairs({0, -1, 1.5, "abc", "2", true, {}}) do
    local ok = pcall(badgesModule.new, storeP, bad)
    assertEqual(ok, false, "非法 session 拒绝：" .. tostring(bad))
  end
end

-- 场景 Q：重启恢复——存档恢复、同会话重发命中回执、新操作继续
do
  local storeQ1 = profileModule.new_store("badge-q")
  local existingBadges = defaultBadges()
  existingBadges[1] = makeBadge(8001, BADGE_T1A, 2, 40005001, {40005101, 40005102},
    {[40005001] = 2, [40005101] = 0, [40005102] = 0})
  storeQ1.save({
    actor = {uin = 10001, name = "单机玩家"},
    items = defaultItems(),
    cardList = {makeCard(1, CARD_A), makeCard(2, CARD_B)},
    badges = existingBadges,
  })
  local bootQ1 = badgesModule.new(storeQ1, 1)
  local wearQ = bootQ1.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 1})
  local lvQ = bootQ1.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 3}}, {sequence = 2})
  local lockQ = bootQ1.handlers.SetBadgeLockStateReq({badgeUid = 8002, locked = true}, {sequence = 3})

  local storeQ2 = profileModule.new_store("badge-q")
  local bootQ2 = badgesModule.new(storeQ2, 1)
  do
    local profile = storeQ2.load()
    assertEqual(findBadgeIn(profile, 8001).wearCardId, CARD_A, "重启后穿戴恢复")
    assertEqual(findBadgeIn(profile, 8001).level, 3, "重启后等级恢复")
    assertEqual(findBadgeIn(profile, 8001).costGold, 300, "重启后 costGold 恢复")
    assertEqual(findBadgeIn(profile, 8002).locked, true, "重启后锁定恢复")
    assertEqual(findCardIn(profile, CARD_A).power, 614, "重启后战力恢复")
    assertEqual(profile.badgesDirty, true, "重启后 badgesDirty 保留")
    assertEqual(profile.cardsDirty, true, "重启后 cardsDirty 保留")
    assertEqual(profile.itemsDirty, true, "重启后 itemsDirty 保留")
    assertEqual(profile.badgeSyncKey, 3, "重启后 badgeSyncKey 恢复")
    assertEqual(profile.cardSyncKey, 2, "重启后 cardSyncKey 恢复")
    assertEqual(itemCount(profile, 5002), 297, "重启后材料扣减恢复")
  end
  local revisionBefore = storeQ2.revision()
  local replayWear = bootQ2.handlers.WearBadgeReq({cardId = CARD_A, badgeUidLst = {8001}}, {sequence = 1})
  assertEqual(serialize(replayWear), serialize(wearQ), "重启后同会话同 seq 返回首次回执")
  local replayLv = bootQ2.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 3}}, {sequence = 2})
  assertEqual(serialize(replayLv), serialize(lvQ), "重启后升级重发返回首次回执")
  local replayLock = bootQ2.handlers.SetBadgeLockStateReq({badgeUid = 8002, locked = false}, {sequence = 3})
  assertEqual(serialize(replayLock), serialize(lockQ), "重启后锁定重发返回首次回执")
  assertEqual(storeQ2.revision(), revisionBefore, "重启后重发不推进版本")
  assertEqual(itemCount(storeQ2.load(), 5002), 297, "重启后重发不重复扣材料")
  local bootQ3 = badgesModule.new(storeQ2, 2)
  local newOp = bootQ3.handlers.LevelupBadgeReq({badgeUid = 8001, itemUid2Count = {[5002] = 3}}, {sequence = 2})
  assertEqual(newOp.badgeInfo.level, 3, "重启后新 session 同 seq 合法操作可执行")
  assertEqual(newOp.badgeInfo.exp, 305, "新 session 累计经验：5+300=305")
end

print("OFFLINE_BADGES_LUA_OK")
