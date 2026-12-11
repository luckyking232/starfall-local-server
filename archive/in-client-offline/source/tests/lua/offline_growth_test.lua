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
local EXP_A = 21010001
local EXP_B = 21010002
local MISC_ITEM = 21000004
local CARD_ID = 90000001
local CARD_ID_NO_COST = 90000002
local FASHION_DEFAULT = 70000001
local UID_BIG = 9007199254740993

local HP, MAX_HP, ATK, DEF = 40000101, 40000102, 40000103, 40000104
local CRT, BLK, EVA, CRT_INT, BLK_INT = 40000201, 40000202, 40000203, 40000204, 40000205

-- 最小合成 TableData（不复制真实账号数据；BaseAttribute 权重与真实配置一致）
local baseCard = {
  [CARD_ID] = {
    id = CARD_ID, grow_model_id = 80000001, grow_cost_model_id = 80000002,
    quality_max = 1, fashion_id = FASHION_DEFAULT,
    star = 5, grade_max = 3,
    max_hp = 1000, atk = 100, def = 50, crt = 200, blk = 100,
    eva = 0, crt_int = 0, blk_int = 0,
    normal_skill = 41000001, special_skill = 41000005, burst_skill = 41000004,
    grow_skill_ids = {41000002},
  },
  [CARD_ID_NO_COST] = {
    id = CARD_ID_NO_COST, grow_model_id = 80000001, grow_cost_model_id = 80000003,
    quality_max = 1, fashion_id = FASHION_DEFAULT,
    max_hp = 1000, atk = 100, def = 50, crt = 200, blk = 100,
    eva = 0, crt_int = 0, blk_int = 0,
  },
  [90000003] = {
    id = 90000003, grow_model_id = 80000001, grow_cost_model_id = 80000002,
    quality_max = 2, fashion_id = FASHION_DEFAULT,
    max_hp = 1000, atk = 100, def = 50, crt = 200, blk = 100,
    eva = 0, crt_int = 0, blk_int = 0,
  },
  [90000004] = {
    id = 90000004, grow_model_id = 80000001, grow_cost_model_id = 80000002,
    quality_max = 1, fashion_id = FASHION_DEFAULT,
    star = 5, grade_max = 3,
    max_hp = 1000, atk = 100, def = 50, crt = 200, blk = 100,
    eva = 0, crt_int = 0, blk_int = 0,
  },
  [90000005] = {
    id = 90000005, grow_model_id = 80000001, grow_cost_model_id = 80000002,
    quality_max = 1, fashion_id = FASHION_DEFAULT,
    star = 5, grade_max = 3,
    max_hp = 1000, atk = 100, def = 50, crt = 200, blk = 100,
    eva = 0, crt_int = 0, blk_int = 0,
  },
}

local baseCardLevelUp = {
  [80000001001] = {id = 80000001001, level_show = 1, add_attr = {"1:40000103:0", "1:40000102:0", "1:40000104:0"}},
  [80000001002] = {id = 80000001002, level_show = 2, add_attr = {"1:40000103:10", "2:40000103:500", "1:40000102:50", "1:40000104:5"}},
  [80000001003] = {id = 80000001003, level_show = 3, add_attr = {"1:40000103:25", "1:40000102:120", "1:40000104:12", "1:40000201:50"}},
  [80000001004] = {id = 80000001004, level_show = 4, add_attr = {"1:40000103:40", "1:40000102:200", "1:40000104:20", "1:40000201:50"}},
  [80000001005] = {id = 80000001005, level_show = 5, add_attr = {"1:40000103:60", "1:40000102:300", "1:40000104:30", "1:40000201:100"}},
}

local baseCardQualityUp = {
  [90000001000] = {id = 90000001000, card_level_max = 5, card_level_max_show = 3, add_attr = {},
    cost = {"1:21000003:200", "1:21030001:2"}},
  [90000001001] = {id = 90000001001, card_level_max = 5, card_level_max_show = 5, add_attr = {"1:40000103:30", "1:40000102:200"},
    unlock_fashion_id = 70000010},
  [90000002000] = {id = 90000002000, card_level_max = 5, card_level_max_show = 3, add_attr = {},
    cost = {"1:21000003:50"}},
  [90000002001] = {id = 90000002001, card_level_max = 5, card_level_max_show = 5, add_attr = {},
    unlock_fashion_id = {70000011, 70000012}},
  [90000003000] = {id = 90000003000, card_level_max = 5, card_level_max_show = 5, add_attr = {},
    cost = {"1:21030001:1"}},
  [90000003001] = {id = 90000003001, card_level_max = 5, card_level_max_show = 5, add_attr = {"1:40000103:10"},
    cost = {"1:21030001:1"}, unlock_fashion_id = 0},
  [90000003002] = {id = 90000003002, card_level_max = 5, card_level_max_show = 5, add_attr = {"1:40000103:20"},
    unlock_fashion_id = 0},
}

local baseCardLevelUpCost = {
  [80000002001] = {id = 80000002001, next_exp = 100, cost_money = 5},
  [80000002002] = {id = 80000002002, next_exp = 150, cost_money = 6},
  [80000002003] = {id = 80000002003, next_exp = 200, cost_money = 7},
  [80000002004] = {id = 80000002004, next_exp = 250, cost_money = 8},
}

local baseFixed = {
  [70010006] = {id = 70010006, array_value = "21000003|21010001|21010002"},
}

local baseItem = {
  [COIN] = {id = COIN, type = 3},
  [EXP_A] = {id = EXP_A, type = 101, effect_value = "1"},
  [EXP_B] = {id = EXP_B, type = 101, effect_value = "30"},
  [MISC_ITEM] = {id = MISC_ITEM, type = 4},
  [21030001] = {id = 21030001, type = 102},
  [21040001] = {id = 21040001, type = 102},
  [21070900] = {id = 21070900, type = 104, effect_value = "90000001|1:21000202:2"},
  [21070901] = {id = 21070901, type = 103, effect_value = "4|5"},
  [21070902] = {id = 21070902, type = 103, effect_value = "1|2|3"},
  [21070903] = {id = 21070903, type = 104, effect_value = "90000099|1:21000202:2"},
  [21070904] = {id = 21070904, type = 104, effect_value = "90000005|1:21000202:2"},
}

-- 与真实 BaseSkill/BaseSkillLevelUp 结构一致：目标级行必须存在，
-- cost 为 "type:itemId:count" 列表（可缺失=免费），need_quality_level 可选
local baseSkill = {
  [41000001] = {id = 41000001, max_level = 3, unlock_quality_level = 0},
  [41000002] = {id = 41000002, max_level = 2},
  [41000005] = {id = 41000005, max_level = 2},
}

local baseSkillLevelUp = {
  [41000001001] = {id = 41000001001, add_attr = {"1:40000103:5"}},
  [41000001002] = {id = 41000001002, cost = {"1:21040001:2", "1:21000003:100"}, add_attr = {"1:40000103:10"}, need_quality_level = 1},
  [41000001003] = {id = 41000001003, cost = {"1:21040001:3"}, add_attr = {"1:40000103:15"}, need_quality_level = 1},
  [41000002001] = {id = 41000002001, cost = {"1:21040001:1"}},
  [41000005001] = {id = 41000005001, add_attr = {"1:40000102:100"}},
}

-- 与真实 BaseCardGradeUp 结构一致：仅 id/cost/unlock_skill_id，
-- 当前档 cost 为升下一档消耗（碎片 type=104、effect_value 首段为所属 cardId），
-- 最高档行无 cost；unlock_skill_id 为达到该档时解锁的技能
local baseCardGradeUp = {
  [90000001000] = {id = 90000001000, cost = {"1:21070900:1"}, unlock_skill_id = 0},
  [90000001001] = {id = 90000001001, cost = {"1:21070900:1"}, unlock_skill_id = 0},
  [90000001002] = {id = 90000001002, cost = {"1:21070900:2"}, unlock_skill_id = 41000012},
  [90000001003] = {id = 90000001003, unlock_skill_id = 41000013},
  [90000004000] = {id = 90000004000, cost = {"1:21070903:1"}, unlock_skill_id = 0},
  [90000004001] = {id = 90000004001, unlock_skill_id = 0},
  [90000005000] = {id = 90000005000, cost = {"1:21070904:1"}, unlock_skill_id = 0},
  [90000005001] = {id = 90000005001, cost = {"1:21070904:1"}, unlock_skill_id = 41000011},
  [90000005003] = {id = 90000005003, unlock_skill_id = 0},
}

-- 与真实 BaseFashion 结构一致：角色时装带 card_id，通用/怪物时装无 card_id 字段
local baseFashion = {
  [70000001] = {id = 70000001, card_id = CARD_ID},
  [70000002] = {id = 70000002, card_id = CARD_ID},
  [70000003] = {id = 70000003, card_id = CARD_ID},
  [70000004] = {id = 70000004, card_id = CARD_ID},
  [70000005] = {id = 70000005, card_id = CARD_ID_NO_COST},
  [70000006] = {id = 70000006},
  [70000008] = {id = 70000008},
  [70000010] = {id = 70000010, card_id = CARD_ID},
  [70000011] = {id = 70000011, card_id = CARD_ID_NO_COST},
  [70000012] = {id = 70000012, card_id = CARD_ID_NO_COST},
  [70000099] = {id = 70000099, card_id = CARD_ID},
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
  BaseCardLevelUpCost = baseCardLevelUpCost,
  BaseFixed = baseFixed,
  BaseItem = baseItem,
  BaseFashion = baseFashion,
  BaseSkill = baseSkill,
  BaseSkillLevelUp = baseSkillLevelUp,
  BaseCardGradeUp = baseCardGradeUp,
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

-- 按真实 CardData.CalculatorCardAttr 卡牌路径结构实现的测试 stub：
-- 基础值 + 升级/突破 add_attr（type1 固定值、type2 万分比，ceil 取整），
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
  local skillAdd = {}
  for skillKey, skillLevel in pairs(cardData.skill2Level or {}) do
    local skillId = tonumber(skillKey)
    if skillId and type(skillLevel) == "number" then
      local row = TableData.GetConfig(skillId * 1000 + skillLevel, "BaseSkillLevelUp")
      for attrId, slot in pairs(parseAddAttr(row and row.add_attr)) do
        local merged = skillAdd[attrId] or {value = 0, valuePer = 0}
        merged.value = merged.value + slot.value
        merged.valuePer = merged.valuePer + slot.valuePer
        skillAdd[attrId] = merged
      end
    end
  end
  local attributes = {}
  for _, row in pairs(TableData.GetTable("BaseAttribute")) do
    if row.id ~= HP then
      local value = (baseConfig[row.name] or 0)
        + (levelAdd[row.id] and levelAdd[row.id].value or 0)
        + (qualityAdd[row.id] and qualityAdd[row.id].value or 0)
        + (skillAdd[row.id] and skillAdd[row.id].value or 0)
      local per = (levelAdd[row.id] and levelAdd[row.id].valuePer or 0)
        + (qualityAdd[row.id] and qualityAdd[row.id].valuePer or 0)
        + (skillAdd[row.id] and skillAdd[row.id].valuePer or 0)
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
local growthModule = require("OfflineGrowth")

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

-- 独立战力公式：floor(sum(attr * BaseAttribute.power) / 10000)
local function expectedPower(attrs)
  local total = 0
  for attrId, value in pairs(attrs) do
    total = total + value * baseAttribute[attrId].power
  end
  return math.floor(total / 10000)
end

local function itemCount(profile, uid)
  for _, item in ipairs(profile.items or {}) do
    if item.itemUid == uid then return item.count end
  end
  return nil
end

local function makeCard(overrides)
  local card = {
    cardUid = 1, uin = 10001, cardId = CARD_ID,
    level = 1, quality = 0, grade = 0, exp = 30, power = 0,
    skill2Level = {}, gradeUpSkills = {}, attributes = {},
    fashionId = FASHION_DEFAULT, ownFashionIds = {["70000004"] = 1690000002},
    badgeAttributes = {}, wearBadgeUids = {}, focus = false,
  }
  for key, value in pairs(overrides or {}) do card[key] = value end
  return card
end

local function defaultItems()
  return {
    {itemUid = 5001, uin = 10001, itemId = COIN, count = 5000, expireStamp = 0},
    {itemUid = 5002, uin = 10001, itemId = EXP_A, count = 300, expireStamp = 0},
    {itemUid = 5003, uin = 10001, itemId = EXP_A, count = 40, expireStamp = 0},
    {itemUid = 5004, uin = 10001, itemId = EXP_B, count = 10, expireStamp = 0},
    {itemUid = 5005, uin = 10001, itemId = MISC_ITEM, count = 5, expireStamp = 0},
    {itemUid = UID_BIG, uin = 10001, itemId = EXP_A, count = 80, expireStamp = 0},
    {itemUid = 5006, uin = 10001, itemId = 21030001, count = 3, expireStamp = 0},
    {itemUid = 5007, uin = 10001, itemId = 21040001, count = 10, expireStamp = 0},
    {itemUid = 5008, uin = 10001, itemId = 21070900, count = 2, expireStamp = 0},
    {itemUid = 5009, uin = 10001, itemId = 21070901, count = 2, expireStamp = 0},
    {itemUid = 5010, uin = 10001, itemId = 21070902, count = 5, expireStamp = 0},
    {itemUid = 5011, uin = 10001, itemId = 21070904, count = 2, expireStamp = 0},
  }
end

local function setItemCount(items, uid, count)
  for _, item in ipairs(items) do
    if item.itemUid == uid then
      item.count = count
      return items
    end
  end
  error("测试道具缺失：" .. tostring(uid))
end

local function newHarness(slot, options)
  options = options or {}
  local store = profileModule.new_store(slot)
  store.save({
    actor = {uin = 10001, name = "单机玩家", level = 1, exp = 0},
    items = options.items or defaultItems(),
    cardList = {options.card or makeCard()},
    ownFashions = options.ownFashions or {
      ["70000002"] = 1690000000,
      [70000003] = 1690000001,
      [70000005] = 1690000003,
      [70000006] = 1690000004,
      [70000007] = 1690000005,
    },
    badges = {},
    teams = {},
    sceneInfos = {},
  })
  return store, growthModule.new(store)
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

-- 升级 1 级（exp 30 -> 100）后的期望属性：atk = ceil((100+10)*1.05) = 116
local EXPECTED_ATTRS_L2 = {
  [HP] = 1050, [MAX_HP] = 1050, [ATK] = 116, [DEF] = 55,
  [CRT] = 200, [BLK] = 100, [EVA] = 0, [CRT_INT] = 0, [BLK_INT] = 0,
}
assertEqual(expectedPower(EXPECTED_ATTRS_L2), 587, "战力公式 floor(sum(attr*power)/10000)")

assertEqual(type(growthModule.new), "function", "OfflineGrowth.new 存在")
do
  local _, probe = newHarness("growth-probe")
  local names = {}
  for name in pairs(probe.handlers) do table.insert(names, name) end
  table.sort(names)
  assertEqual(serialize(names), serialize({"ChangeCardFashionReq", "GradeUpCardReq", "LevelupCardReq", "LevelupCardSkillReq", "MultiGradeUpCardReq", "QualityUpCardReq"}), "handlers 仅包含六个成长请求")
end

-- 场景 A：一次升级真实扣费/扣材料、协议字段、无徽章属性与战力
local storeA, growthA = newHarness("growth-a")
calculatorCalls = {}
local rspA = growthA.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
do
  local info = rspA.updateInfo
  assertEqual(info.cardId, CARD_ID, "updateInfo.cardId")
  assertEqual(info.basic[1], 2, "basic[1] 新等级")
  assertEqual(info.basic[7], 0, "basic[7] 新经验 30+70-100=0")
  assertEqual(info.basic[6], 587, "basic[6] 战力")
  assertEqual(info.syncKey, 1, "syncKey 首次为 1")
  assertEqual(info.attributes[ATK], 116, "百分比加成 ceil((100+10)*1.05)=116")
  assertEqual(serialize(info.attributes), serialize(EXPECTED_ATTRS_L2), "attributes 全量且与公式一致")
  local allowedUpdate = {cardId = true, basic = true, attributes = true, syncKey = true}
  for key in pairs(info) do
    assertTrue(allowedUpdate[key], "updateInfo 出现协议外字段：" .. tostring(key))
  end
  local allowedBasic = {[1] = true, [6] = true, [7] = true}
  for key in pairs(info.basic) do
    assertTrue(allowedBasic[key], "basic 出现协议外字段：" .. tostring(key))
  end
  local profile = storeA.load()
  local card = profile.cardList[1]
  assertEqual(card.level, 2, "落盘等级")
  assertEqual(card.exp, 0, "落盘经验")
  assertEqual(card.power, 587, "落盘战力")
  assertEqual(serialize(card.attributes), serialize(EXPECTED_ATTRS_L2), "落盘属性")
  assertEqual(profile.cardsDirty, true, "cardsDirty 置位")
  assertEqual(profile.itemsDirty, true, "itemsDirty 置位")
  assertEqual(profile.cardSyncKey, 1, "cardSyncKey 单调 +1")
  assertEqual(itemCount(profile, 5002), 230, "按 itemUid 扣 70 个材料")
  assertEqual(itemCount(profile, 5001), 4650, "扣金币 70*5=350")
  assertEqual(itemCount(profile, 5003), 40, "同名 itemId 另一堆不误扣")
  assertEqual(itemCount(profile, UID_BIG), 80, "其他材料不动")
  assertEqual(#calculatorCalls, 2, "属性与战力各算一次")
  assertEqual(calculatorCalls[1].hasBadge, false, "无徽章卡第一次调用不带徽章")
  assertEqual(calculatorCalls[2].hasBadge, false, "无徽章卡第二次调用不带徽章")
end

-- 场景 B：徽章——下发 attributes 不含徽章，power 含徽章（ceil 百分比 + init）
local badgeCard = makeCard({badgeAttributes = {"40000103:5:1000"}})
local storeB, growthB = newHarness("growth-b", {card = badgeCard})
calculatorCalls = {}
local rspB = growthB.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
do
  local info = rspB.updateInfo
  assertEqual(info.attributes[ATK], 116, "下发 attributes 不含徽章加成")
  assertEqual(serialize(info.attributes), serialize(EXPECTED_ATTRS_L2), "下发 attributes 与无徽章一致")
  local withBadge = clone(EXPECTED_ATTRS_L2)
  withBadge[ATK] = 133
  assertEqual(expectedPower(withBadge), 604, "含徽章战力公式 ceil(116*1.1)+5=133 -> 604")
  assertEqual(info.basic[6], 604, "basic[6] 战力含徽章")
  local badgeCalls, plainCalls = 0, 0
  for _, call in ipairs(calculatorCalls) do
    if call.hasBadge then badgeCalls = badgeCalls + 1 else plainCalls = plainCalls + 1 end
  end
  assertEqual(#calculatorCalls, 2, "徽章卡同样两次调用")
  assertEqual(plainCalls, 1, "attributes 用清掉徽章的副本计算")
  assertEqual(badgeCalls, 1, "power 用含徽章属性计算")
  local card = storeB.load().cardList[1]
  assertEqual(card.attributes[ATK], 116, "落盘属性不含徽章")
  assertEqual(card.power, 604, "落盘战力含徽章")
  assertEqual(serialize(card.badgeAttributes), serialize({"40000103:5:1000"}), "徽章数据不被修改")
end

-- 场景 C：经验溢出保留（effect_value=30，需 70 -> 用 3 个溢出 20）
local storeC, growthC = newHarness("growth-c")
local rspC = growthC.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5004] = 3}}, {sequence = 1})
do
  assertEqual(rspC.updateInfo.basic[1], 2, "溢出升级等级")
  assertEqual(rspC.updateInfo.basic[7], 20, "溢出经验 30+90-100=20")
  local profile = storeC.load()
  assertEqual(profile.cardList[1].exp, 20, "落盘溢出经验")
  assertEqual(itemCount(profile, 5004), 7, "扣 3 个 effect30 道具")
  assertEqual(itemCount(profile, 5001), 4985, "金币 3*5=15")
end

-- 场景 D：itemUid 与 itemId 的区别、未知道具
local storeD, growthD = newHarness("growth-d")
expectRejected(storeD, function()
  growthD.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[EXP_A] = 70}}, {sequence = 1})
end, "以 itemId 冒充 itemUid 拒绝")
expectRejected(storeD, function()
  growthD.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5005] = 1}}, {sequence = 2})
end, "非经验道具（无 effect_value）拒绝")
expectRejected(storeD, function()
  growthD.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5001] = 70}}, {sequence = 3})
end, "金币 uid 不是经验道具拒绝")
expectRejected(storeD, function()
  growthD.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[999999] = 70}}, {sequence = 4})
end, "未知道具 uid 拒绝")
do
  local profile = storeD.load()
  assertEqual(itemCount(profile, 5001), 5000, "拒绝后金币不变")
  assertEqual(itemCount(profile, 5002), 300, "拒绝后材料不变")
  assertEqual(profile.cardList[1].level, 1, "拒绝后等级不变")
end

-- 场景 E：64 位 itemUid（字符串键与数字键）
local storeE, growthE = newHarness("growth-e")
local rspE = growthE.handlers.LevelupCardReq(
  {cardId = CARD_ID, itemUid2Count = {["9007199254740993"] = 70}},
  {sequence = 1}
)
do
  assertEqual(rspE.updateInfo.basic[1], 2, "字符串 64 位 uid 键可结算")
  assertEqual(itemCount(storeE.load(), UID_BIG), 10, "字符串键命中 64 位 uid 堆")
end
local storeE2, growthE2 = newHarness("growth-e2")
local rspE2 = growthE2.handlers.LevelupCardReq(
  {cardId = CARD_ID, itemUid2Count = {[UID_BIG] = 70}},
  {sequence = 1}
)
do
  assertEqual(rspE2.updateInfo.basic[1], 2, "数字 64 位 uid 键可结算")
  assertEqual(itemCount(storeE2.load(), UID_BIG), 10, "数字键命中 64 位 uid 堆")
end

-- 场景 F：满级 / 突破上限 / 不足 / 非法数量 / 未知卡 / 缺配置
local storeF1, growthF1 = newHarness("growth-f1", {card = makeCard({quality = 1, level = 5, exp = 0})})
expectRejected(storeF1, function()
  growthF1.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 1}}, {sequence = 1})
end, "满级（quality_max 的 card_level_max）拒绝")

local storeF2, growthF2 = newHarness("growth-f2", {card = makeCard({level = 3, exp = 0})})
expectRejected(storeF2, function()
  growthF2.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 1}}, {sequence = 1})
end, "等级达当前突破上限（level_show >= card_level_max_show）拒绝")

local storeF3, growthF3 = newHarness("growth-f3")
expectRejected(storeF3, function()
  growthF3.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5003] = 70}}, {sequence = 1})
end, "材料不足（40 < 70）拒绝")

local poorItems = defaultItems()
poorItems[1].count = 100
local storeF4, growthF4 = newHarness("growth-f4", {items = poorItems})
expectRejected(storeF4, function()
  growthF4.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
end, "金币不足（100 < 350）拒绝")

local storeF5, growthF5 = newHarness("growth-f5")
local illegalCounts = {0, -5, 1.5, "70", 69, 71}
for index, count in ipairs(illegalCounts) do
  expectRejected(storeF5, function()
    growthF5.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = count}}, {sequence = 10 + index})
  end, "非法数量 " .. tostring(count) .. " 拒绝")
end
expectRejected(storeF5, function()
  growthF5.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {}}, {sequence = 20})
end, "空消耗表拒绝")
expectRejected(storeF5, function()
  growthF5.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70, [5004] = 3}}, {sequence = 21})
end, "多种道具同发拒绝（原客户端一次一种）")
expectRejected(storeF5, function()
  growthF5.handlers.LevelupCardReq({cardId = 90000099, itemUid2Count = {[5002] = 70}}, {sequence = 22})
end, "未拥有卡牌拒绝")
expectRejected(storeF5, function()
  growthF5.handlers.LevelupCardReq(nil, {sequence = 23})
end, "空消息拒绝")
expectRejected(storeF5, function()
  growthF5.handlers.LevelupCardReq({cardId = "90000001", itemUid2Count = {[5002] = 70}}, {sequence = 24})
end, "字符串 cardId 拒绝")
expectRejected(storeF5, function()
  growthF5.handlers.LevelupCardReq({cardId = CARD_ID}, {sequence = 25})
end, "缺失 itemUid2Count 拒绝")

local storeF6, growthF6 = newHarness("growth-f6", {card = makeCard({cardId = CARD_ID_NO_COST})})
expectRejected(storeF6, function()
  growthF6.handlers.LevelupCardReq({cardId = CARD_ID_NO_COST, itemUid2Count = {[5002] = 70}}, {sequence = 1})
end, "缺 BaseCardLevelUpCost 配置拒绝而不是猜数值")

do
  local storeF7, growthF7 = newHarness("growth-f7")
  local originalGetConfig = TableData.GetConfig
  TableData.GetConfig = function(id, tableName)
    if tableName == "BaseFixed" then return nil end
    return originalGetConfig(id, tableName)
  end
  local ok = pcall(function()
    growthF7.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
  end)
  TableData.GetConfig = originalGetConfig
  assertEqual(ok, false, "缺 BaseFixed 70010006 拒绝而不是猜道具")
  assertEqual(storeF7.load().cardList[1].level, 1, "缺配置不落盘")
  local retry = growthF7.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
  assertEqual(retry.updateInfo.basic[1], 2, "恢复配置后同 sequence 可正常结算")
end

-- 场景 G：幂等——同 sequence 返回首次完整回执，键含请求名
local storeG, growthG = newHarness("growth-g")
local firstG = growthG.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 9})
do
  local revisionBefore = storeG.revision()
  local snapshotBefore = serialize(storeG.load())
  local replay = growthG.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 9})
  assertEqual(serialize(replay), serialize(firstG), "同 sequence 重发返回首次完整回执")
  assertEqual(storeG.revision(), revisionBefore, "重发不推进存档版本")
  assertEqual(serialize(storeG.load()), snapshotBefore, "重发不重复扣费")
end
do
  local fashion = growthG.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000002}, {sequence = 9})
  assertEqual(fashion.updateInfo.basic[8], 70000002, "跨请求同 sequence 不串键（时装正常结算）")
  assertEqual(fashion.updateInfo.syncKey, 2, "cardSyncKey 跨请求单调 +1")
end
do
  local replayFirst = growthG.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 9})
  assertEqual(serialize(replayFirst), serialize(firstG), "后续变更后重发仍返回首次回执")
  local second = growthG.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 150}}, {sequence = 10})
  assertEqual(second.updateInfo.basic[1], 3, "不同 sequence 正常再升一级")
  assertEqual(second.updateInfo.basic[7], 0, "第二级经验 0+150-150=0")
  assertEqual(second.updateInfo.syncKey, 3, "cardSyncKey 继续单调 +1")
  local profile = storeG.load()
  assertEqual(itemCount(profile, 5002), 80, "第二次扣材料 230-150=80")
  assertEqual(itemCount(profile, 5001), 3750, "第二次扣金币 150*6=900")
end

-- 场景 H：重启恢复
local storeH1, growthH1 = newHarness("growth-h")
local firstH = growthH1.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
growthH1.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000003}, {sequence = 2})
local storeH2 = profileModule.new_store("growth-h")
local growthH2 = growthModule.new(storeH2)
do
  local profile = storeH2.load()
  assertEqual(profile.cardList[1].level, 2, "重启后等级恢复")
  assertEqual(profile.cardList[1].exp, 0, "重启后经验恢复")
  assertEqual(profile.cardList[1].fashionId, 70000003, "重启后时装恢复")
  assertEqual(profile.cardSyncKey, 2, "重启后 cardSyncKey 恢复")
  assertEqual(profile.cardsDirty, true, "重启后 cardsDirty 保留")
  assertEqual(profile.itemsDirty, true, "重启后 itemsDirty 保留")
  assertEqual(itemCount(profile, 5002), 230, "重启后材料扣减恢复")
end
do
  local revisionBefore = storeH2.revision()
  local replay = growthH2.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
  assertEqual(serialize(replay), serialize(firstH), "重启后同 sequence 返回首次回执")
  assertEqual(storeH2.revision(), revisionBefore, "重启后重发不推进版本")
  assertEqual(itemCount(storeH2.load(), 5002), 230, "重启后重发不重复扣材料")
  local replayFashion = growthH2.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000002}, {sequence = 2})
  assertEqual(replayFashion.updateInfo.basic[8], 70000003, "重启后时装重发返回首次结果")
  assertEqual(storeH2.load().cardList[1].fashionId, 70000003, "重启后时装重发不覆盖")
  local third = growthH2.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 150}}, {sequence = 3})
  assertEqual(third.updateInfo.basic[1], 3, "重启后新请求可继续升级")
end

-- 场景 I：时装——拥有校验、协议字段、不动所有权与物品
local fashionBadgeCard = makeCard({badgeAttributes = {"40000103:5:1000"}})
local storeI, growthI = newHarness("growth-i", {card = fashionBadgeCard})
do
  local attrsL1Badge = {
    [HP] = 1000, [MAX_HP] = 1000, [ATK] = 115, [DEF] = 50,
    [CRT] = 200, [BLK] = 100, [EVA] = 0, [CRT_INT] = 0, [BLK_INT] = 0,
  }
  assertEqual(expectedPower(attrsL1Badge), 561, "1 级含徽章战力公式 ceil(100*1.1)+5=115 -> 561")
  local itemsBefore = serialize(storeI.load().items)
  local ownBefore = serialize(storeI.load().ownFashions)
  calculatorCalls = {}
  local rsp = growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000002}, {sequence = 1})
  local info = rsp.updateInfo
  assertEqual(info.cardId, CARD_ID, "时装 updateInfo.cardId")
  assertEqual(info.basic[8], 70000002, "basic[8] 新时装")
  assertEqual(info.basic[6], 561, "basic[6] 战力含徽章")
  assertEqual(info.syncKey, 1, "时装 syncKey 首次为 1")
  local allowedUpdate = {cardId = true, basic = true, syncKey = true}
  for key in pairs(info) do
    assertTrue(allowedUpdate[key], "时装 updateInfo 出现协议外字段：" .. tostring(key))
  end
  local allowedBasic = {[6] = true, [8] = true}
  for key in pairs(info.basic) do
    assertTrue(allowedBasic[key], "时装 basic 出现协议外字段：" .. tostring(key))
  end
  assertEqual(info.attributes, nil, "时装回执不带 attributes（真实客户端不消费、无属性变化）")
  local profile = storeI.load()
  assertEqual(profile.cardList[1].fashionId, 70000002, "落盘时装")
  assertEqual(profile.cardsDirty, true, "时装 cardsDirty 置位")
  assertEqual(profile.itemsDirty, nil, "时装不置 itemsDirty")
  assertEqual(profile.cardSyncKey, 1, "时装 cardSyncKey +1")
  assertEqual(serialize(profile.items), itemsBefore, "时装不扣物品")
  assertEqual(serialize(profile.ownFashions), ownBefore, "时装不修改 ownFashions 所有权")
  assertEqual(#calculatorCalls, 1, "时装只算一次战力")
  assertEqual(calculatorCalls[1].hasBadge, true, "时装战力含徽章")
  local replay = growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000003}, {sequence = 1})
  assertEqual(serialize(replay), serialize(rsp), "时装同 sequence 返回首次回执")
  assertEqual(storeI.load().cardList[1].fashionId, 70000002, "时装重发不覆盖")
end
do
  local second = growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000003}, {sequence = 2})
  assertEqual(second.updateInfo.basic[8], 70000003, "ownFashions 数字键拥有")
  local third = growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000004}, {sequence = 3})
  assertEqual(third.updateInfo.basic[8], 70000004, "card.ownFashionIds 字符串键拥有")
  local back = growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = FASHION_DEFAULT}, {sequence = 4})
  assertEqual(back.updateInfo.basic[8], FASHION_DEFAULT, "BaseCard 默认 fashion_id 始终拥有")
  assertEqual(storeI.load().cardSyncKey, 4, "时装 cardSyncKey 持续单调")
end
expectRejected(storeI, function()
  growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000099}, {sequence = 5})
end, "未拥有时装拒绝")
expectRejected(storeI, function()
  growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = "70000002"}, {sequence = 6})
end, "字符串 fashionId 拒绝")
expectRejected(storeI, function()
  growthI.handlers.ChangeCardFashionReq({cardId = 90000099, fashionId = 70000002}, {sequence = 7})
end, "时装未知卡牌拒绝")
expectRejected(storeI, function()
  growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000002.5}, {sequence = 8})
end, "非整数 fashionId 拒绝")
expectRejected(storeI, function()
  growthI.handlers.ChangeCardFashionReq(nil, {sequence = 9})
end, "时装空消息拒绝")

-- 场景 I2：BaseFashion 配置校验——拥有 A 卡时装不能穿到 B 卡
do
  local common = growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000006}, {sequence = 10})
  assertEqual(common.updateInfo.basic[8], 70000006, "无 card_id 的通用时装确已拥有可换")
  assertEqual(storeI.load().cardSyncKey, 5, "通用时装 cardSyncKey 继续单调")
end
local errCross = expectRejected(storeI, function()
  growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000005}, {sequence = 11})
end, "拥有但 BaseFashion.card_id=90000002 的时装穿到 90000001 拒绝")
assertTrue(errCross:find("90000002") ~= nil, "错误需指明时装归属卡牌：" .. errCross)
expectRejected(storeI, function()
  growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000007}, {sequence = 12})
end, "拥有但缺 BaseFashion 配置拒绝而不是放行")
expectRejected(storeI, function()
  growthI.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000008}, {sequence = 13})
end, "无 card_id 通用时装未拥有拒绝")

-- 场景 J：缺 sequence 必须明确报错
do
  local storeJ, growthJ = newHarness("growth-j")
  local err = expectRejected(storeJ, function()
    growthJ.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, nil)
  end, "升级缺失 head 拒绝")
  assertTrue(err:find("sequence") ~= nil, "错误需指明 sequence：" .. err)
  expectRejected(storeJ, function()
    growthJ.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {})
  end, "升级缺失 head.sequence 拒绝")
  expectRejected(storeJ, function()
    growthJ.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = ""})
  end, "升级空 sequence 拒绝")
  local errFashion = expectRejected(storeJ, function()
    growthJ.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000002}, nil)
  end, "时装缺失 head 拒绝")
  assertTrue(errFashion:find("sequence") ~= nil, "时装错误需指明 sequence：" .. errFashion)
  expectRejected(storeJ, function()
    growthJ.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000002}, {})
  end, "时装缺失 head.sequence 拒绝")
end

-- 场景 K：transactionSession 会话键——重启后同 sequence 的新请求不被旧回执吞掉
do
  local storeK = newHarness("growth-k")
  do
    local p = storeK.load()
    p.transactionSession = 1
    storeK.save(p)
  end
  local growthK1 = growthModule.new(storeK, 1)
  local firstK = growthK1.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
  assertEqual(firstK.updateInfo.basic[1], 2, "会话 1 首次升级")
  assertEqual(firstK.updateInfo.syncKey, 1, "会话 1 syncKey")
  local replayK1 = growthK1.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
  assertEqual(serialize(replayK1), serialize(firstK), "同会话同 sequence 返回首次完整回执")
  assertEqual(itemCount(storeK.load(), 5002), 230, "同会话重发不重复扣费")
  do
    local p = storeK.load()
    p.transactionSession = 2
    storeK.save(p)
  end
  local growthK2 = growthModule.new(storeK, 2)
  local secondK = growthK2.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 150}}, {sequence = 1})
  assertEqual(secondK.updateInfo.basic[1], 3, "新会话同 sequence 继续升级，不被旧回执吞掉")
  assertEqual(secondK.updateInfo.basic[7], 0, "新会话升级经验 0+150-150=0")
  assertEqual(secondK.updateInfo.syncKey, 2, "cardSyncKey 跨会话单调")
  assertEqual(itemCount(storeK.load(), 5002), 80, "新会话再次扣材料 230-150=80")
  assertEqual(itemCount(storeK.load(), 5001), 3750, "新会话再次扣金币 4650-900=3750")
  local revisionBeforeK = storeK.revision()
  local replayK2 = growthK2.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 150}}, {sequence = 1})
  assertEqual(serialize(replayK2), serialize(secondK), "同新会话重发返回该会话首次回执")
  assertEqual(storeK.revision(), revisionBeforeK, "同新会话重发不推进版本")
  assertEqual(itemCount(storeK.load(), 5002), 80, "同新会话重发只执行一次")
  local replayK1Again = growthK1.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
  assertEqual(serialize(replayK1Again), serialize(firstK), "旧会话回执按旧键取回不受新会话影响")
  assertEqual(itemCount(storeK.load(), 5002), 80, "旧会话重发不改变现状")
  local fashionK1 = growthK1.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000002}, {sequence = 7})
  assertEqual(fashionK1.updateInfo.basic[8], 70000002, "会话 1 时装结算")
  local fashionK2 = growthK2.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000003}, {sequence = 7})
  assertEqual(fashionK2.updateInfo.basic[8], 70000003, "时装同 sequence 跨会话正常结算")
  assertEqual(storeK.load().cardList[1].fashionId, 70000003, "新会话时装落盘")
  local fashionK2Replay = growthK2.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000002}, {sequence = 7})
  assertEqual(fashionK2Replay.updateInfo.basic[8], 70000003, "同新会话时装重发返回首次结果")
  assertEqual(storeK.load().cardList[1].fashionId, 70000003, "时装重发不覆盖")
end

-- 场景 K2：未传 session 时从 profile.transactionSession 读取，nil 回落 1
do
  local storeK2 = newHarness("growth-k2")
  local fallback1 = growthModule.new(storeK2)
  local r1 = fallback1.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
  assertEqual(r1.updateInfo.basic[1], 2, "无 transactionSession 回落会话 1")
  local explicit1 = growthModule.new(storeK2, 1)
  local r1Replay = explicit1.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
  assertEqual(serialize(r1Replay), serialize(r1), "回落会话 1 与显式会话 1 同键")
  do
    local p = storeK2.load()
    p.transactionSession = 2
    storeK2.save(p)
  end
  local fallback2 = growthModule.new(storeK2)
  local r2 = fallback2.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 150}}, {sequence = 1})
  assertEqual(r2.updateInfo.basic[1], 3, "未传 session 读取 transactionSession=2 继续升级")
  local explicit2 = growthModule.new(storeK2, 2)
  local r2Replay = explicit2.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 150}}, {sequence = 1})
  assertEqual(serialize(r2Replay), serialize(r2), "读取的会话 2 与显式会话 2 同键")
end

-- 场景 K3：session 必须为正整数
do
  local storeK3 = newHarness("growth-k3")
  local badSessions = {0, -2, 1.5, "2", true}
  for index, bad in ipairs(badSessions) do
    local err = expectRejected(storeK3, function()
      return growthModule.new(storeK3, bad)
    end, "非法 session " .. tostring(bad) .. " 拒绝")
    if index == 1 then
      assertTrue(err:find("session") ~= nil, "错误需指明 session：" .. err)
    end
  end
  do
    local p = storeK3.load()
    p.transactionSession = 0
    storeK3.save(p)
  end
  expectRejected(storeK3, function()
    return growthModule.new(storeK3)
  end, "存档 transactionSession 非正整数拒绝而不是猜")
  do
    local p = storeK3.load()
    p.transactionSession = 3
    storeK3.save(p)
  end
  local growthK3 = growthModule.new(storeK3)
  local r3 = growthK3.handlers.LevelupCardReq({cardId = CARD_ID, itemUid2Count = {[5002] = 70}}, {sequence = 1})
  assertEqual(r3.updateInfo.basic[1], 2, "合法 transactionSession 正常结算")
end

-- 场景 L：突破（QualityUpCardReq）
local EXPECTED_ATTRS_Q1 = {
  [HP] = 1500, [MAX_HP] = 1500, [ATK] = 190, [DEF] = 80,
  [CRT] = 300, [BLK] = 100, [EVA] = 0, [CRT_INT] = 0, [BLK_INT] = 0,
}
assertEqual(expectedPower(EXPECTED_ATTRS_Q1), 863, "突破后战力公式")
local storeL1, growthL1 = newHarness("growth-l1", {card = makeCard({level = 5, quality = 0, exp = 30})})
do
  local rsp = growthL1.handlers.QualityUpCardReq({cardId = CARD_ID}, {sequence = 1})
  local info = rsp.updateInfo
  assertEqual(info.cardId, CARD_ID, "突破 updateInfo.cardId")
  assertEqual(info.basic[2], 1, "basic[2] 新突破等级")
  assertEqual(info.basic[6], 863, "basic[6] 战力")
  assertEqual(info.basic[7], nil, "经验未变化不带 basic[7]")
  assertEqual(info.syncKey, 1, "突破 syncKey 首次为 1")
  assertEqual(serialize(info.attributes), serialize(EXPECTED_ATTRS_Q1), "突破 attributes 全量无徽章")
  assertEqual(type(info.ownFashionIds), "table", "有时装解锁必须返回完整 ownFashionIds")
  assertEqual(info.ownFashionIds[70000004], 1690000002, "ownFashionIds 含既有所有权")
  assertEqual(type(info.ownFashionIds[70000010]), "number", "ownFashionIds 含新解锁时装与获得时间")
  local allowedUpdate = {cardId = true, basic = true, attributes = true, syncKey = true, ownFashionIds = true}
  for key in pairs(info) do
    assertTrue(allowedUpdate[key], "突破 updateInfo 出现协议外字段：" .. tostring(key))
  end
  local allowedBasic = {[2] = true, [6] = true}
  for key in pairs(info.basic) do
    assertTrue(allowedBasic[key], "突破 basic 出现协议外字段：" .. tostring(key))
  end
  local profile = storeL1.load()
  local card = profile.cardList[1]
  assertEqual(card.quality, 1, "落盘突破等级")
  assertEqual(card.level, 5, "突破不改等级")
  assertEqual(card.exp, 30, "突破不改经验")
  assertEqual(card.power, 863, "落盘战力")
  assertEqual(serialize(card.attributes), serialize(EXPECTED_ATTRS_Q1), "落盘属性")
  assertEqual(card.ownFashionIds[70000010], info.ownFashionIds[70000010], "card.ownFashionIds 补获得时间")
  assertEqual(profile.ownFashions[70000010], info.ownFashionIds[70000010], "profile.ownFashions 补获得时间")
  assertEqual(profile.fashionDirty, true, "fashionDirty 置位")
  assertEqual(profile.cardsDirty, true, "cardsDirty 置位")
  assertEqual(profile.itemsDirty, true, "itemsDirty 置位")
  assertEqual(profile.cardSyncKey, 1, "cardSyncKey +1")
  assertEqual(itemCount(profile, 5001), 4800, "扣金币 200")
  assertEqual(itemCount(profile, 5006), 1, "扣突破材料 3-2=1")
  local fashion = growthL1.handlers.ChangeCardFashionReq({cardId = CARD_ID, fashionId = 70000010}, {sequence = 2})
  assertEqual(fashion.updateInfo.basic[8], 70000010, "解锁后的时装可立即穿戴（归属校验通过）")
end

-- 突破不解锁时装（unlock_fashion_id=0）与列表形式
local storeL2, growthL2 = newHarness("growth-l2", {card = makeCard({cardId = 90000003, level = 5, quality = 0})})
do
  local rsp = growthL2.handlers.QualityUpCardReq({cardId = 90000003}, {sequence = 1})
  local info = rsp.updateInfo
  assertEqual(info.basic[2], 1, "90000003 突破到 1")
  assertEqual(info.ownFashionIds, nil, "unlock_fashion_id=0 不返回 ownFashionIds")
  assertEqual(info.basic[6], 776, "90000003 突破战力")
  local profile = storeL2.load()
  assertEqual(profile.fashionDirty, nil, "无时装解锁不置 fashionDirty")
  assertEqual(itemCount(profile, 5006), 2, "扣突破材料 3-1=2")
  assertEqual(itemCount(profile, 5001), 5000, "该档无金币消耗")
end
local storeL3, growthL3 = newHarness("growth-l3", {card = makeCard({cardId = CARD_ID_NO_COST, level = 5, quality = 0})})
do
  local rsp = growthL3.handlers.QualityUpCardReq({cardId = CARD_ID_NO_COST}, {sequence = 1})
  local info = rsp.updateInfo
  assertEqual(info.basic[2], 1, "90000002 突破到 1")
  assertEqual(type(info.ownFashionIds), "table", "列表 unlock_fashion_id 返回完整 ownFashionIds")
  assertEqual(type(info.ownFashionIds[70000011]), "number", "列表时装 70000011 解锁")
  assertEqual(type(info.ownFashionIds[70000012]), "number", "列表时装 70000012 解锁")
  assertEqual(info.basic[6], 766, "90000002 突破战力")
  local profile = storeL3.load()
  assertEqual(type(profile.ownFashions[70000011]), "number", "ownFashions 补 70000011")
  assertEqual(type(profile.ownFashions[70000012]), "number", "ownFashions 补 70000012")
  assertEqual(itemCount(profile, 5001), 4950, "扣金币 50")
end

-- 突破门槛与失败回滚
local storeL4, growthL4 = newHarness("growth-l4", {card = makeCard({level = 4, quality = 0})})
expectRejected(storeL4, function()
  growthL4.handlers.QualityUpCardReq({cardId = CARD_ID}, {sequence = 1})
end, "等级未达 card_level_max 拒绝")
local storeL4b, growthL4b = newHarness("growth-l4b", {card = makeCard({level = 5, quality = 1})})
expectRejected(storeL4b, function()
  growthL4b.handlers.QualityUpCardReq({cardId = CARD_ID}, {sequence = 1})
end, "已满突破（quality_max）拒绝")
local lackItems = defaultItems()
lackItems[7].count = 1
local storeL4c, growthL4c = newHarness("growth-l4c", {card = makeCard({level = 5, quality = 0}), items = lackItems})
expectRejected(storeL4c, function()
  growthL4c.handlers.QualityUpCardReq({cardId = CARD_ID}, {sequence = 1})
end, "突破材料不足拒绝")
do
  assertEqual(itemCount(storeL4c.load(), 5001), 5000, "材料不足金币不扣")
end
local poorCoin = defaultItems()
poorCoin[1].count = 100
local storeL4d, growthL4d = newHarness("growth-l4d", {card = makeCard({level = 5, quality = 0}), items = poorCoin})
expectRejected(storeL4d, function()
  growthL4d.handlers.QualityUpCardReq({cardId = CARD_ID}, {sequence = 1})
end, "突破金币不足拒绝")
expectRejected(storeL4d, function()
  growthL4d.handlers.QualityUpCardReq({cardId = 90000099}, {sequence = 2})
end, "突破未知卡牌拒绝")
expectRejected(storeL4d, function()
  growthL4d.handlers.QualityUpCardReq(nil, {sequence = 3})
end, "突破空消息拒绝")
expectRejected(storeL4d, function()
  growthL4d.handlers.QualityUpCardReq({cardId = "90000001"}, {sequence = 4})
end, "突破字符串 cardId 拒绝")

-- 突破幂等、跨会话与重启（90000003 quality_max=2 可两次突破）
local storeL5 = newHarness("growth-l5", {card = makeCard({cardId = 90000003, level = 5, quality = 0})})
do
  local growthS1 = growthModule.new(storeL5, 1)
  local first = growthS1.handlers.QualityUpCardReq({cardId = 90000003}, {sequence = 1})
  assertEqual(first.updateInfo.basic[2], 1, "会话 1 突破到 1")
  assertEqual(itemCount(storeL5.load(), 5006), 2, "会话 1 扣材料")
  local replay = growthS1.handlers.QualityUpCardReq({cardId = 90000003}, {sequence = 1})
  assertEqual(serialize(replay), serialize(first), "同会话重发返回首次回执")
  assertEqual(itemCount(storeL5.load(), 5006), 2, "同会话重发不重复扣")
  local growthS2 = growthModule.new(storeL5, 2)
  local second = growthS2.handlers.QualityUpCardReq({cardId = 90000003}, {sequence = 1})
  assertEqual(second.updateInfo.basic[2], 2, "新会话同 sequence 合法突破可执行")
  assertEqual(second.updateInfo.basic[6], 786, "二次突破战力")
  assertEqual(itemCount(storeL5.load(), 5006), 1, "新会话再次扣材料")
  local replay2 = growthS2.handlers.QualityUpCardReq({cardId = 90000003}, {sequence = 1})
  assertEqual(serialize(replay2), serialize(second), "同新会话重发只执行一次")
  assertEqual(itemCount(storeL5.load(), 5006), 1, "重发不再扣")
  local restarted = profileModule.new_store("growth-l5")
  local growthR = growthModule.new(restarted, 2)
  assertEqual(restarted.load().cardList[1].quality, 2, "重启后突破等级恢复")
  local replayR = growthR.handlers.QualityUpCardReq({cardId = 90000003}, {sequence = 1})
  assertEqual(serialize(replayR), serialize(second), "重启后同会话同 sequence 返回首次回执")
  assertEqual(itemCount(restarted.load(), 5006), 1, "重启后重发不重复扣")
end

-- 场景 M：技能升级（LevelupCardSkillReq）
local storeM1, growthM1 = newHarness("growth-m1", {card = makeCard({skill2Level = {[41000001] = 1}})})
expectRejected(storeM1, function()
  growthM1.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
end, "need_quality_level 不足拒绝（quality 0 < 1）")
do
  assertEqual(storeM1.load().cardList[1].skill2Level[41000001], 1, "拒绝后技能等级不变")
end

local EXPECTED_ATTRS_SKILL2 = {
  [HP] = 1200, [MAX_HP] = 1200, [ATK] = 140, [DEF] = 50,
  [CRT] = 200, [BLK] = 100, [EVA] = 0, [CRT_INT] = 0, [BLK_INT] = 0,
}
assertEqual(expectedPower(EXPECTED_ATTRS_SKILL2), 653, "技能升级后战力公式")
local storeM2, growthM2 = newHarness("growth-m2", {card = makeCard({quality = 1, skill2Level = {[41000001] = 1}})})
do
  local rsp = growthM2.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
  local info = rsp.updateInfo
  assertEqual(info.cardId, CARD_ID, "技能 updateInfo.cardId")
  assertEqual(info.basic[6], 653, "basic[6] 战力")
  assertEqual(serialize(info.skill2Level), serialize({[41000001] = 2}), "skill2Level 增量仅目标技能")
  assertEqual(info.syncKey, 1, "技能 syncKey 首次为 1")
  assertEqual(info.skillUpFinishStamp, nil, "不得编造 skillUpFinishStamp")
  assertEqual(serialize(info.attributes), serialize(EXPECTED_ATTRS_SKILL2), "技能影响属性需全量同步")
  assertEqual(info.attributes[ATK], 140, "技能 add_attr 生效 100+30+10=140")
  local allowedUpdate = {cardId = true, basic = true, skill2Level = true, attributes = true, syncKey = true}
  for key in pairs(info) do
    assertTrue(allowedUpdate[key], "技能 updateInfo 出现协议外字段：" .. tostring(key))
  end
  local allowedBasic = {[6] = true}
  for key in pairs(info.basic) do
    assertTrue(allowedBasic[key], "技能 basic 出现协议外字段：" .. tostring(key))
  end
  local profile = storeM2.load()
  local card = profile.cardList[1]
  assertEqual(card.skill2Level[41000001], 2, "落盘技能等级")
  assertEqual(card.power, 653, "落盘战力")
  assertEqual(serialize(card.attributes), serialize(EXPECTED_ATTRS_SKILL2), "落盘属性")
  assertEqual(profile.cardsDirty, true, "cardsDirty 置位")
  assertEqual(profile.itemsDirty, true, "itemsDirty 置位")
  assertEqual(profile.cardSyncKey, 1, "cardSyncKey +1")
  assertEqual(itemCount(profile, 5007), 8, "扣技能材料 10-2=8")
  assertEqual(itemCount(profile, 5001), 4900, "扣金币 100")
end

-- 技能解锁路径：免费解锁与带消耗解锁
local storeM3, growthM3 = newHarness("growth-m3", {card = makeCard({skill2Level = {}})})
do
  local free = growthM3.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000005}, {sequence = 1})
  assertEqual(serialize(free.updateInfo.skill2Level), serialize({[41000005] = 1}), "配置技能可解锁到 1 级")
  assertEqual(free.updateInfo.attributes[MAX_HP], 1100, "解锁技能 add_attr 生效")
  assertEqual(storeM3.load().itemsDirty, nil, "免费解锁不置 itemsDirty")
  assertEqual(itemCount(storeM3.load(), 5007), 10, "免费解锁不扣材料")
  local paid = growthM3.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000002}, {sequence = 2})
  assertEqual(serialize(paid.updateInfo.skill2Level), serialize({[41000002] = 1}), "grow_skill_ids 技能可解锁")
  assertEqual(itemCount(storeM3.load(), 5007), 9, "解锁扣材料 10-1=9")
  assertEqual(storeM3.load().itemsDirty, true, "扣材料置 itemsDirty")
end

-- JSON 字符串键兼容
local storeM4, growthM4 = newHarness("growth-m4", {card = makeCard({quality = 1, skill2Level = {["41000001"] = 1}})})
do
  local rsp = growthM4.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
  assertEqual(serialize(rsp.updateInfo.skill2Level), serialize({[41000001] = 2}), "Rsp 用数字键")
  local card = storeM4.load().cardList[1]
  assertEqual(card.skill2Level["41000001"], 2, "字符串键原位更新")
  assertEqual(card.skill2Level[41000001], nil, "不产生重复数字键")
end

-- 技能失败用例
local storeM5, growthM5 = newHarness("growth-m5", {card = makeCard({quality = 1, skill2Level = {[41000001] = 3}})})
expectRejected(storeM5, function()
  growthM5.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
end, "技能已满级拒绝")
expectRejected(storeM5, function()
  growthM5.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000099}, {sequence = 2})
end, "未知技能（不在配置且未解锁）拒绝")
expectRejected(storeM5, function()
  growthM5.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000004}, {sequence = 3})
end, "配置技能缺 BaseSkill 行拒绝")
do
  local unlock = growthM5.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000005}, {sequence = 4})
  assertEqual(serialize(unlock.updateInfo.skill2Level), serialize({[41000005] = 1}), "先免费解锁 41000005")
end
expectRejected(storeM5, function()
  growthM5.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000005}, {sequence = 5})
end, "缺 BaseSkillLevelUp 目标级行拒绝")
expectRejected(storeM5, function()
  growthM5.handlers.LevelupCardSkillReq({cardId = 90000099, skillId = 41000001}, {sequence = 6})
end, "技能未知卡牌拒绝")
expectRejected(storeM5, function()
  growthM5.handlers.LevelupCardSkillReq(nil, {sequence = 7})
end, "技能空消息拒绝")
expectRejected(storeM5, function()
  growthM5.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = "41000001"}, {sequence = 8})
end, "字符串 skillId 拒绝")
expectRejected(storeM5, function()
  growthM5.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001.5}, {sequence = 9})
end, "非整数 skillId 拒绝")
local lackSkillItems = defaultItems()
lackSkillItems[8].count = 1
local storeM5b, growthM5b = newHarness("growth-m5b", {card = makeCard({quality = 1, skill2Level = {[41000001] = 1}}), items = lackSkillItems})
expectRejected(storeM5b, function()
  growthM5b.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
end, "技能材料不足拒绝")
local poorCoinM = defaultItems()
poorCoinM[1].count = 50
local storeM5c, growthM5c = newHarness("growth-m5c", {card = makeCard({quality = 1, skill2Level = {[41000001] = 1}}), items = poorCoinM})
expectRejected(storeM5c, function()
  growthM5c.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
end, "技能金币不足拒绝")

-- 技能幂等、跨会话与重启
local storeM6 = newHarness("growth-m6", {card = makeCard({quality = 1, skill2Level = {[41000001] = 1}})})
do
  local growthS1 = growthModule.new(storeM6, 1)
  local first = growthS1.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
  assertEqual(serialize(first.updateInfo.skill2Level), serialize({[41000001] = 2}), "会话 1 技能升到 2")
  assertEqual(itemCount(storeM6.load(), 5007), 8, "会话 1 扣材料")
  local replay = growthS1.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
  assertEqual(serialize(replay), serialize(first), "同会话重发返回首次回执")
  assertEqual(itemCount(storeM6.load(), 5007), 8, "同会话重发不重复扣")
  local growthS2 = growthModule.new(storeM6, 2)
  local second = growthS2.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
  assertEqual(serialize(second.updateInfo.skill2Level), serialize({[41000001] = 3}), "新会话同 sequence 合法升级可执行")
  assertEqual(second.updateInfo.basic[6], 658, "技能 3 级战力")
  assertEqual(itemCount(storeM6.load(), 5007), 5, "新会话再扣材料 8-3=5")
  local restarted = profileModule.new_store("growth-m6")
  local growthR = growthModule.new(restarted, 2)
  assertEqual(restarted.load().cardList[1].skill2Level[41000001], 3, "重启后技能等级恢复")
  local replayR = growthR.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
  assertEqual(serialize(replayR), serialize(second), "重启后同会话重发返回首次回执")
  local growthS3 = growthModule.new(restarted, 3)
  expectRejected(restarted, function()
    growthS3.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = 1})
  end, "重启后新会话满级技能仍拒绝")
end

-- 场景 N：新处理器缺 sequence 必须明确报错
do
  local storeN, growthN = newHarness("growth-n")
  local errQ = expectRejected(storeN, function()
    growthN.handlers.QualityUpCardReq({cardId = CARD_ID}, nil)
  end, "突破缺失 head 拒绝")
  assertTrue(errQ:find("sequence") ~= nil, "突破错误需指明 sequence：" .. errQ)
  expectRejected(storeN, function()
    growthN.handlers.QualityUpCardReq({cardId = CARD_ID}, {})
  end, "突破缺失 head.sequence 拒绝")
  local errS = expectRejected(storeN, function()
    growthN.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, nil)
  end, "技能缺失 head 拒绝")
  assertTrue(errS:find("sequence") ~= nil, "技能错误需指明 sequence：" .. errS)
  expectRejected(storeN, function()
    growthN.handlers.LevelupCardSkillReq({cardId = CARD_ID, skillId = 41000001}, {sequence = ""})
  end, "技能空 sequence 拒绝")
end

-- 场景 P：普通觉醒（GradeUpCardReq）
local EXPECTED_ATTRS_BASE = {
  [HP] = 1000, [MAX_HP] = 1000, [ATK] = 100, [DEF] = 50,
  [CRT] = 200, [BLK] = 100, [EVA] = 0, [CRT_INT] = 0, [BLK_INT] = 0,
}
assertEqual(expectedPower(EXPECTED_ATTRS_BASE), 546, "基础战力公式")
local storeP1, growthP1 = newHarness("growth-p1", {card = makeCard({grade = 0})})
do
  local rsp = growthP1.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  local info = rsp.updateInfo
  assertEqual(info.cardId, CARD_ID, "觉醒 updateInfo.cardId")
  assertEqual(info.basic[5], 1, "basic[5] 新星級（客户端据此刻 unlock_skill_ids 与 UpdateMsgData）")
  assertEqual(info.basic[6], 546, "basic[6] 战力（觉醒不改属性公式）")
  assertEqual(info.skill2Level, nil, "unlock_skill_id=0 不返回 skill2Level")
  assertEqual(info.gradeUpSkills, nil, "真实 BaseCardGradeUp 无技能等级字段，不编造 gradeUpSkills")
  assertEqual(serialize(info.attributes), serialize(EXPECTED_ATTRS_BASE), "觉醒 attributes 全量")
  assertEqual(info.syncKey, 1, "觉醒 syncKey 首次为 1")
  local allowedUpdate = {cardId = true, basic = true, attributes = true, syncKey = true}
  for key in pairs(info) do
    assertTrue(allowedUpdate[key], "觉醒 updateInfo 出现协议外字段：" .. tostring(key))
  end
  local allowedBasic = {[5] = true, [6] = true}
  for key in pairs(info.basic) do
    assertTrue(allowedBasic[key], "觉醒 basic 出现协议外字段：" .. tostring(key))
  end
  local profile = storeP1.load()
  local card = profile.cardList[1]
  assertEqual(card.grade, 1, "落盘星级")
  assertEqual(serialize(card.skill2Level), serialize({}), "无解锁时 skill2Level 不变")
  assertEqual(serialize(card.gradeUpSkills), serialize({}), "gradeUpSkills 不被捏造")
  assertEqual(profile.cardsDirty, true, "cardsDirty 置位")
  assertEqual(profile.itemsDirty, true, "itemsDirty 置位")
  assertEqual(profile.cardSyncKey, 1, "cardSyncKey +1")
  assertEqual(itemCount(profile, 5008), 1, "扣专属碎片 2-1=1")
  assertEqual(itemCount(profile, 5009), 2, "有碎片时不动通用星材")
  local replay = growthP1.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(serialize(replay), serialize(rsp), "觉醒同会话重发返回首次回执")
  assertEqual(itemCount(storeP1.load(), 5008), 1, "觉醒重发不重复扣")
end

-- 觉醒解锁技能与通用星材替代
local storeP2, growthP2 = newHarness("growth-p2", {card = makeCard({grade = 1})})
do
  local rsp = growthP2.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(rsp.updateInfo.basic[5], 2, "觉醒到 2 星")
  assertEqual(serialize(rsp.updateInfo.skill2Level), serialize({[41000012] = 0}), "达到档位解锁技能（初始 0 级）")
  assertEqual(rsp.updateInfo.basic[6], 546, "解锁 0 级技能不改战力")
  assertEqual(storeP2.load().cardList[1].skill2Level[41000012], 0, "落盘解锁技能")
end
local noDebris = setItemCount(defaultItems(), 5008, 0)
local storeP3, growthP3 = newHarness("growth-p3", {card = makeCard({grade = 0}), items = noDebris})
do
  local rsp = growthP3.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(rsp.updateInfo.basic[5], 1, "无碎片时通用星材可替代")
  assertEqual(itemCount(storeP3.load(), 5009), 1, "替代扣通用星材 2-1=1")
  assertEqual(itemCount(storeP3.load(), 5008), 0, "碎片保持 0")
end
local mixedItems = setItemCount(setItemCount(defaultItems(), 5008, 1), 5009, 2)
local storeP3b, growthP3b = newHarness("growth-p3b", {card = makeCard({grade = 2}), items = mixedItems})
do
  local rsp = growthP3b.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(rsp.updateInfo.basic[5], 3, "2→3 星（该档消耗×2）")
  assertEqual(serialize(rsp.updateInfo.skill2Level), serialize({[41000013] = 0}), "3 星解锁 41000013")
  assertEqual(itemCount(storeP3b.load(), 5008), 0, "先扣专属碎片 1-1=0")
  assertEqual(itemCount(storeP3b.load(), 5009), 1, "不足部分通用星材补 2-1=1")
end

-- 觉醒失败用例
local mismatchItems = setItemCount(setItemCount(defaultItems(), 5008, 0), 5009, 0)
local storeP4, growthP4 = newHarness("growth-p4", {card = makeCard({grade = 0}), items = mismatchItems})
expectRejected(storeP4, function()
  growthP4.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
end, "通用星材星级不符（1|2|3 不能替代 5 星卡）拒绝")
do
  assertEqual(itemCount(storeP4.load(), 5010), 5, "星级不符的通用星材不误扣")
end
local emptyItems = setItemCount(setItemCount(mismatchItems, 5010, 0), 5009, 0)
local storeP5, growthP5 = newHarness("growth-p5", {card = makeCard({grade = 0}), items = emptyItems})
expectRejected(storeP5, function()
  growthP5.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
end, "觉醒材料不足拒绝（不空成功）")
local storeP6, growthP6 = newHarness("growth-p6", {card = makeCard({grade = 3})})
expectRejected(storeP6, function()
  growthP6.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
end, "已满星（grade_max）拒绝")
local storeP7, growthP7 = newHarness("growth-p7", {card = makeCard({cardId = 90000004, grade = 0})})
expectRejected(storeP7, function()
  growthP7.handlers.GradeUpCardReq({cardId = 90000004}, {sequence = 1})
end, "碎片归属其他卡牌（effect_value cardId 不符）拒绝")
expectRejected(storeP7, function()
  growthP7.handlers.GradeUpCardReq(nil, {sequence = 2})
end, "觉醒空消息拒绝")
expectRejected(storeP7, function()
  growthP7.handlers.GradeUpCardReq({cardId = "90000001"}, {sequence = 3})
end, "觉醒字符串 cardId 拒绝")

-- 觉醒幂等、跨会话与重启
local storeP8 = newHarness("growth-p8", {card = makeCard({grade = 0})})
do
  local growthS1 = growthModule.new(storeP8, 1)
  local first = growthS1.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(first.updateInfo.basic[5], 1, "会话 1 觉醒到 1")
  assertEqual(itemCount(storeP8.load(), 5008), 1, "会话 1 扣碎片")
  local growthS2 = growthModule.new(storeP8, 2)
  local second = growthS2.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(second.updateInfo.basic[5], 2, "新会话同 sequence 合法觉醒可执行")
  assertEqual(itemCount(storeP8.load(), 5008), 0, "新会话再扣碎片")
  local restarted = profileModule.new_store("growth-p8")
  local growthR = growthModule.new(restarted, 2)
  assertEqual(restarted.load().cardList[1].grade, 2, "重启后星级恢复")
  local replayR = growthR.handlers.GradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(serialize(replayR), serialize(second), "重启后同会话重发返回首次回执")
  assertEqual(itemCount(restarted.load(), 5008), 0, "重启后重发不重复扣")
end

-- 场景 Q：连续觉醒（MultiGradeUpCardReq）
local storeQ1, growthQ1 = newHarness("growth-q1", {card = makeCard({grade = 0})})
do
  local rsp = growthQ1.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  local info = rsp.updateInfo
  assertEqual(info.basic[5], 3, "basic[5] 连续升到 3 星（客户端据此刻刷新）")
  assertEqual(info.basic[6], 546, "连续觉醒战力")
  assertEqual(serialize(info.skill2Level), serialize({[41000012] = 0, [41000013] = 0}), "各档解锁技能全部返回")
  assertEqual(serialize(info.attributes), serialize(EXPECTED_ATTRS_BASE), "连续觉醒 attributes 全量")
  assertEqual(info.syncKey, 1, "连续觉醒 syncKey")
  assertEqual(info.gradeUpSkills, nil, "不编造 gradeUpSkills")
  local allowedUpdate = {cardId = true, basic = true, skill2Level = true, attributes = true, syncKey = true}
  for key in pairs(info) do
    assertTrue(allowedUpdate[key], "连续觉醒 updateInfo 出现协议外字段：" .. tostring(key))
  end
  local profile = storeQ1.load()
  assertEqual(profile.cardList[1].grade, 3, "落盘连续星级")
  assertEqual(itemCount(profile, 5008), 0, "碎片 2 个全部扣除（1+1）")
  assertEqual(itemCount(profile, 5009), 0, "第 3 档 ×2 由通用星材支付 2-2=0")
  assertEqual(profile.cardSyncKey, 1, "cardSyncKey 只 +1")
  assertEqual(profile.cardsDirty, true, "cardsDirty 置位")
  assertEqual(profile.itemsDirty, true, "itemsDirty 置位")
end

-- 连续觉醒部分成功与逐档检查
local partialItems = setItemCount(setItemCount(defaultItems(), 5008, 1), 5009, 0)
local storeQ2, growthQ2 = newHarness("growth-q2", {card = makeCard({grade = 0}), items = partialItems})
do
  local rsp = growthQ2.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(rsp.updateInfo.basic[5], 1, "材料只够 1 档就升 1 档")
  assertEqual(itemCount(storeQ2.load(), 5008), 0, "部分成功扣除对应材料")
  assertEqual(storeQ2.load().cardList[1].grade, 1, "部分成功落盘")
end
local storeQ3 = newHarness("growth-q3", {card = makeCard({grade = 0}), items = setItemCount(setItemCount(defaultItems(), 5008, 0), 5009, 0)})
expectRejected(storeQ3, function()
  local growthQ3 = growthModule.new(storeQ3)
  growthQ3.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
end, "连续觉醒 0 档可升拒绝（不空成功）")
local storeQ4 = newHarness("growth-q4", {card = makeCard({grade = 3})})
expectRejected(storeQ4, function()
  local growthQ4 = growthModule.new(storeQ4)
  growthQ4.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
end, "连续觉醒已满星拒绝")
local storeQ5 = newHarness("growth-q5", {card = makeCard({cardId = 90000005, grade = 0})})
expectRejected(storeQ5, function()
  local growthQ5 = growthModule.new(storeQ5)
  growthQ5.handlers.MultiGradeUpCardReq({cardId = 90000005}, {sequence = 1})
end, "中间档配置缺失整体回滚（第 2 档行缺失）")
do
  local profile = storeQ5.load()
  assertEqual(profile.cardList[1].grade, 0, "回滚后星级不变")
  assertEqual(itemCount(profile, 5011), 2, "回滚后材料不变")
end

-- 连续觉醒幂等、跨会话与重启
local storeQ6 = newHarness("growth-q6", {card = makeCard({grade = 0}), items = setItemCount(setItemCount(defaultItems(), 5008, 1), 5009, 0)})
do
  local growthS1 = growthModule.new(storeQ6, 1)
  local first = growthS1.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(first.updateInfo.basic[5], 1, "会话 1 连续觉醒 1 档")
  local replay = growthS1.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(serialize(replay), serialize(first), "同会话重发返回首次回执")
  do
    local p = storeQ6.load()
    setItemCount(p.items, 5008, 3)
    storeQ6.save(p)
  end
  local growthS2 = growthModule.new(storeQ6, 2)
  local second = growthS2.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(second.updateInfo.basic[5], 3, "新会话同 sequence 补足材料后继续连升")
  assertEqual(itemCount(storeQ6.load(), 5008), 0, "新会话扣 3 个碎片（1+2）")
  local restarted = profileModule.new_store("growth-q6")
  local growthR = growthModule.new(restarted, 2)
  assertEqual(restarted.load().cardList[1].grade, 3, "重启后连续觉醒恢复")
  local replayR = growthR.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  assertEqual(serialize(replayR), serialize(second), "重启后同会话重发返回首次回执")
  local growthS3 = growthModule.new(restarted, 3)
  expectRejected(restarted, function()
    growthS3.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = 1})
  end, "重启后新会话满星仍拒绝")
end

-- 场景 R：觉醒处理器缺 sequence 必须明确报错
do
  local storeR, growthR = newHarness("growth-r")
  local errG = expectRejected(storeR, function()
    growthR.handlers.GradeUpCardReq({cardId = CARD_ID}, nil)
  end, "觉醒缺失 head 拒绝")
  assertTrue(errG:find("sequence") ~= nil, "觉醒错误需指明 sequence：" .. errG)
  local errM = expectRejected(storeR, function()
    growthR.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {})
  end, "连续觉醒缺失 head.sequence 拒绝")
  assertTrue(errM:find("sequence") ~= nil, "连续觉醒错误需指明 sequence：" .. errM)
  expectRejected(storeR, function()
    growthR.handlers.MultiGradeUpCardReq({cardId = CARD_ID}, {sequence = ""})
  end, "连续觉醒空 sequence 拒绝")
end

print("OFFLINE_GROWTH_LUA_OK")
