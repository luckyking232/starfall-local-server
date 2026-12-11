-- Read the frozen client configuration and run the original card attribute calculator.
-- The Python caller verifies each source before sending it as ASCII hex on stdin.
local sources = {}
local bytes = {}
for value = 0, 255 do bytes[string.format("%02x", value)] = string.char(value) end
for line in io.lines() do
  local name, raw = line:match("^([%a_][%w_]*) ([0-9a-f]+)$")
  assert(name and #raw % 2 == 0 and not sources[name], "invalid locked Lua input")
  sources[name] = raw:gsub("..", bytes)
end

local loaded = {}
package.path = ""
package.cpath = ""
package.searchers = {function(name)
  local source = assert(sources[name], "refusing unlocked Lua module: " .. name)
  local module = assert(load(source, "@" .. name .. ".lua", "t"))
  loaded[name] = true
  return module, name
end}

IsBattleServer = false  -- Let the original TableData load configuration parts on demand.
require("Util")
printError = function(...) io.stderr:write(table.concat({...}, " "), "\n") end
require("Proto")
TableData = require("TableData")
require("CardData")
local json = require("Json")

local function row(name, id)
  local value = TableData.GetConfig(id, name, true)
  assert(type(value) == "table" and value.id == id, name .. " missing matching row " .. id)
  return value
end

local function jsonMap(values)
  -- The game's JSON encoder treats sparse integer keys as array indices.
  local result = {}
  for key, value in pairs(values) do result[tostring(key)] = value end
  return result
end

local function card(id)
  local base = row("BaseCard", id)
  assert(math.type(base.level) == "integer" and base.level >= 1, "invalid BaseCard level")
  assert(math.type(base.quality) == "integer" and base.quality >= 0, "invalid BaseCard quality")
  assert(math.type(base.grade) == "integer" and base.grade >= 0, "invalid BaseCard grade")
  row("BaseFashion", base.fashion_id)
  row("BaseCardLevelUp", base.grow_model_id * 1000 + base.level)
  row("BaseCardQualityUp", id * 1000 + base.quality)
  local skills = {}
  for _, field in ipairs({"normal_skill", "special_skill", "burst_skill"}) do
    local skill = base[field]
    assert(math.type(skill) == "integer" and skill > 0 and not skills[skill], "invalid BaseCard skill: " .. field)
    row("BaseSkill", skill)
    row("BaseSkillLevelUp", skill * 1000 + 1)
    skills[skill] = 1
  end
  local result = {
    cardId = id, level = base.level, quality = base.quality, grade = base.grade,
    fashionId = base.fashion_id, skill2Level = skills,
  }
  result.attributes = CardData.CalculatorCardAttr(result, {})
  local maxHp = result.attributes[ProtoEnum.ATTR_ID.MAX_HP]
  assert(maxHp and maxHp > 0, "original card calculator returned no positive maximum HP")
  -- Match the archived OfflineGrowth.computePower formula for a card without badges.
  local weighted = 0
  for attrId, value in pairs(result.attributes) do
    local attribute = row("BaseAttribute", attrId)
    assert(math.tointeger(value) and math.type(attribute.power) == "integer", "invalid BaseAttribute weighting")
    weighted = weighted + value * attribute.power
  end
  result.power = math.floor(weighted / 10000)
  assert(result.power > 0, "original card attributes returned no positive power")
  result.attributes = jsonMap(result.attributes)
  result.skill2Level = jsonMap(result.skill2Level)
  return result
end

local function stage(chapter, index)
  local id = chapter.stages[index]
  local current = row("BaseStage", id)
  assert(current.chapter_id == chapter.id and current.chapter_type == chapter.type, "stage does not match chapter")
  return current
end

local main = row("BaseChapter", 50000101)
local tower = row("BaseChapter", 50000201)
assert(main.type == 1 and tower.type == 2, "unexpected main or tower scene type")
local prior, current = stage(main, 1), stage(main, 2)
assert(current.pre == prior.id and prior.next[1] == current.id, "main stages are not consecutive")
local towerFirst = stage(tower, 1)

-- Initial grants only. The configured item types and growth system remain authoritative.
local itemIds = {21000004, 21000003, 21010001}
for _, id in ipairs(itemIds) do row("BaseItem", id) end
local levelItems = row("BaseFixed", 70010006).array_value
assert(("|" .. levelItems .. "|"):find("|21010001|", 1, true), "experience grant is not a configured growth item")

local cards = {card(10000117), card(10000227)}
local modules = {}
for name in pairs(loaded) do modules[#modules + 1] = name .. ".lua" end
table.sort(modules)
io.write(json.encode({
  cards = cards, itemIds = itemIds, modules = modules,
  main = {id = main.id, prior = prior.id, stage = current.id},
  tower = {id = tower.id, stage = towerFirst.id},
}))
