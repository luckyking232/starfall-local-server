-- Host-only forensic probe. Every game module is a roundtripped frozen bytecode chunk.
local root, mode, strength, phaseArgument = ...
assert(root and mode, "usage: probe.lua repo mode [weak|strong] [phase]")
local work = root .. "/build/codex-world-boss-runtime-research"
local originalCache = root .. "/build/codex-arena-isolation-research/bytecode"
local moduleReads, rngCalls = {}, 0
local observed = {"BattleMgr", "BattleData", "BattleControl", "BattleScene", "TableData", "CardData", "Proto", "MessageSendToGameServer"}
local host = {}
for _, key in ipairs(observed) do
  host[key] = {sentinel = key}
  _G[key] = host[key]
end
local packageBefore, libraryBefore = {}, {}
for key, value in pairs(package.loaded) do packageBefore[key] = value end
for _, key in ipairs({"math","string","table","utf8"}) do
  libraryBefore[key] = {}
  for name, fn in pairs(_G[key]) do libraryBefore[key][name] = fn end
end

local function copy(value, seen)
  if type(value) ~= "table" then
    assert(value == nil or type(value) == "boolean" or type(value) == "number" or type(value) == "string")
    return value
  end
  assert(getmetatable(value) == nil)
  seen = seen or {}
  assert(not seen[value], "cyclic boundary data")
  seen[value] = true
  local result = {}
  for k, v in pairs(value) do result[copy(k, seen)] = copy(v, seen) end
  seen[value] = nil
  return result
end

local function json(value)
  local kind = type(value)
  if kind == "string" then
    return '"' .. value:gsub('[%z\1-\31\\"]', function(c)
      if c == '"' or c == '\\' then return '\\' .. c end
      return ("\\u%04x"):format(c:byte())
    end) .. '"'
  elseif kind == "number" then
    assert(value == value and math.abs(value) < math.huge, "non-finite result")
    return math.type(value) == "integer" and tostring(value) or string.format("%.17g", value)
  elseif kind == "boolean" then
    return tostring(value)
  elseif kind == "nil" then
    return "null"
  end
  assert(kind == "table")
  local keys = {}
  local array = #value > 0
  for key in pairs(value) do
    keys[#keys + 1] = key
    if math.type(key) ~= "integer" or key < 1 or key > #value then array = false end
  end
  array = array and #keys == #value
  local rows = {}
  if array then
    for index, element in ipairs(value) do rows[index] = json(element) end
    return "[" .. table.concat(rows, ",") .. "]"
  end
  table.sort(keys, function(a,b) return tostring(a) < tostring(b) end)
  for i, key in ipairs(keys) do rows[i] = json(tostring(key)) .. ":" .. json(value[key]) end
  return "{" .. table.concat(rows, ",") .. "}"
end

local function save(name, value)
  local file = assert(io.open(work .. "/" .. name .. ".json", "wb"))
  file:write(json(value), "\n")
  file:close()
end

local function environment()
  local env = {IsBattleServer=true, IsBattleTest=false, package={loaded={}}, os={clock=os.clock}}
  for name in ("assert error ipairs next pairs pcall rawequal rawget rawset select setmetatable getmetatable tonumber tostring type xpcall _VERSION"):gmatch("%S+") do
    env[name] = _G[name]
  end
  for key, source in pairs(libraryBefore) do
    env[key] = {}
    for name, fn in pairs(source) do env[key][name] = fn end
  end
  env.math.random = function()
    rngCalls = rngCalls + 1
    error("original battle used host random", 0)
  end
  env.math.randomseed = env.math.random
  env._G = env
  local loading = {}
  function env.require(name)
    assert(type(name) == "string" and name:match("^[%a_][%w_]*$"), "invalid original module")
    local loaded = env.package.loaded
    if loaded[name] ~= nil and loaded[name] ~= false then return loaded[name] end
    assert(not loading[name], "recursive require of " .. name)
    loading[name] = true
    local file = io.open(work .. "/host/" .. name .. ".lua", "rb")
      or io.open(originalCache .. "/" .. name .. ".lua", "rb")
    assert(file, "MISSING_BINARY " .. name)
    local bytes = file:read("a")
    file:close()
    assert(bytes:sub(1, 5) == "\27Lua\84", name)
    local chunk = assert(load(bytes, "@" .. name .. ".bytes", "b", env))
    moduleReads[name] = true
    local result = chunk(name)
    loading[name] = nil
    if result ~= nil then loaded[name] = result end
    if loaded[name] == nil then loaded[name] = true end
    return loaded[name]
  end
  env.require("Util")
  env.Proto = env.require("Proto")
  assert(env.ProtoEnum.SCENE_TYPE.WORLD_BOSS == 34)
  env.require("GlobalConst")
  env.TableData = env.require("TableData")
  local originalGetConfig = env.TableData.GetConfig
  env.TableData.GetConfig = function(id, name, noPrint)
    local row = originalGetConfig(id, name, noPrint)
    if row ~= nil then return row end
    local config = env.TableData.GetTable(name)
    if config and config.step and type(id) == "number" and id >= config.minId and id <= config.maxId then
      local index = math.floor((id - config.minId) / config.step)
      local tag = name .. "Part" .. index
      if not config.requiredSplitTable[index] then
        env.require(tag)
        for key, val in pairs(assert(env[tag], tag)) do config[key] = val end
        env[tag], env.package.loaded[tag] = nil, nil
        config.requiredSplitTable[index] = true
      end
      return config[id]
    end
  end
  env.MathUtil = env.require("MathUtil")
  env.NumberUtil = env.require("NumberUtil")
  env.StringUtil = env.require("StringUtil")
  env.require("ActorScriptList")
  env.require("CardScriptList")
  env.require("BattleScriptList")
  return env
end

local function checkIsolation()
  for key, value in pairs(host) do
    assert(rawequal(_G[key], value) and value.sentinel == key, key .. " escaped private scope")
  end
  for key, value in pairs(packageBefore) do assert(rawequal(package.loaded[key], value), key) end
  for key, value in pairs(package.loaded) do assert(rawequal(packageBefore[key], value), key) end
  for key, before in pairs(libraryBefore) do
    for name, fn in pairs(before) do assert(rawequal(_G[key][name], fn), key .. "." .. name) end
    for name, fn in pairs(_G[key]) do assert(rawequal(before[name], fn), key .. "." .. name) end
  end
  assert(rngCalls == 0)
end

local function writeModules(label)
  local all = {}
  for name in pairs(moduleReads) do all[#all + 1] = name end
  table.sort(all)
  local file = assert(io.open(work .. "/required-" .. label .. ".txt", "wb"))
  file:write(table.concat(all, "\n"), "\n")
  file:close()
end

local function requireRow(env, tableName, id)
  return assert(env.TableData.GetConfig(id, tableName), tableName .. " missing " .. tostring(id))
end

local function makeCard(env, id, pos, uin, uid, strong)
  local cfg = requireRow(env, "BaseCard", id)
  local grade = strong and cfg.grade_max or cfg.grade
  local quality = strong and cfg.quality_max or cfg.quality
  assert(cfg.level == 1)
  local level = strong and requireRow(env, "BaseCardQualityUp", id * 1000 + quality).card_level_max or cfg.level
  requireRow(env, "BaseCardLevelUp", cfg.grow_model_id * 1000 + level)
  local skillMap = env.CardData.GetCardSkillFromConfig(id, quality, grade)
  local skillLevels = {}
  for skillId, skillLevel in pairs(skillMap) do
    if skillLevel == 0 then
      local first = requireRow(env, "BaseSkillLevelUp", skillId * 1000 + 1)
      assert(not first.need_quality_level or first.need_quality_level <= quality)
      skillLevel = 1
    end
    if strong then
      local skill = requireRow(env, "BaseSkill", skillId)
      while skill.max_level and skillLevel < skill.max_level do
        local upgrade = requireRow(env, "BaseSkillLevelUp", skillId * 1000 + skillLevel + 1)
        if upgrade.need_quality_level and upgrade.need_quality_level > quality then break end
        skillLevel = skillLevel + 1
      end
    end
    skillLevels[#skillLevels + 1] = {skillId=skillId, level=skillLevel}
  end
  table.sort(skillLevels, function(a,b) return a.skillId < b.skillId end)
  local unit = {uid=uid, uin=uin, id=id, pos=pos, level=level, quality=quality, grade=grade,
                fashionId=cfg.fashion_id, skillLevels=skillLevels, badgeSuitIds={}, badgeAttributes={}}
  unit.maxHp = assert(env.CardData.CalculatorCardAttr(unit)[env.ProtoEnum.ATTR_ID.MAX_HP])
  unit.hp = unit.maxHp
  assert(unit.hp > 0)
  return unit, cfg.type
end

local function candidates(env)
  local rows = {}
  for id, cfg in pairs(env.TableData.GetTable("BaseCard")) do
    if cfg.quality_max and cfg.grade_max and cfg.quality_max > 0 and cfg.grade_max > 0 and cfg.fashion_id then
      rows[#rows + 1] = {id=id, role=cfg.type, star=cfg.star, maxQuality=cfg.quality_max,
                         maxGrade=cfg.grade_max, skill=cfg.special_skill, uniqueSkill=cfg.unique_skill}
    end
  end
  table.sort(rows, function(a,b) return a.id < b.id end)
  save("candidates", rows)
  return rows
end

local function makeInit(env, strength, seasonPhase)
  local strong = strength ~= "weak"
  local uin = 910000001
  local left = {uin=uin, unitList={}, burstId=1001, burstOrderSetting={}, allSealIds={},
                sealBigAttrs={}, attrItemIds={}}
  local boss = requireRow(env, "BaseWorldBoss", 50700000 + seasonPhase)
  assert(boss.phase == seasonPhase)
  local chapter = requireRow(env, "BaseChapter", boss.chapter_id)
  local stage = requireRow(env, "BaseStage", chapter.stages[1])
  local map = requireRow(env, "BaseMap", stage.map_id)
  local rosters = {
    strong = {{10000101,604}, {10000134,606}, {10000104,104}, {10000118,303},
              {10000109,605}, {10000115,703}, {10000116,205}, {10000125,607}},
    healing = {{10000223,604}, {10000147,603}, {10000131,605}, {10000167,606},
               {10000133,303}, {10000173,304}, {10000164,305}, {10000116,306}},
    weak = {{10000101,604}}
  }
  local roster = assert(rosters[strength], strength)
  local max = requireRow(env, "BasePlayerLevelUp", 60).arrange_num
  assert(#roster <= max)
  local sites, used, roleCounts = {}, {}, {0,0}
  for i, pos in ipairs(map.role_site) do sites[pos] = map.role_site_type[i] end
  for i, row in ipairs(roster) do
    local id, pos = row[1], row[2]
    assert(not used[pos], "duplicated position")
    used[pos] = true
    local unit, job = makeCard(env, id, pos, uin, 9000000000000 + i, strong)
    assert(sites[pos] and sites[pos] & (1 << (job - 1)) ~= 0, ("invalid position %d for %d job %d"):format(pos,id,job))
    roleCounts[job <= 2 and 1 or 2] = roleCounts[job <= 2 and 1 or 2] + 1
    left.unitList[i] = unit
  end
  assert(not map.melee_num or roleCounts[1] <= map.melee_num)
  assert(not map.remote_num or roleCounts[2] <= map.remote_num)
  left.leaderCardId = left.unitList[1].id
  local fixture = assert(loadfile(root .. "/patches/lua/OfflineBattleFixture.lua", "t", {}))()
  assert(#fixture.initData.randomSeeds > 0)
  return {
    seqId=91000 + seasonPhase * 10 + ({weak=1,strong=2,healing=3})[strength], sceneType=stage.chapter_type, stageId=stage.id,
    randomSeeds=copy(fixture.initData.randomSeeds), actorLeft=left, limitFrame=stage.limit_frame,
    actorRight={uin=0,monsterGroupId=stage.monster_group_list[1],unitList={},burstId=0,
                burstOrderSetting={},allSealIds={},sealBigAttrs={},attrItemIds={}},
    mapId=stage.map_id, extData=tostring(boss.id), quickBattle=false
  }
end

local function observe(env)
  local control, world, data = env.BattleControl, env.BattleScene, env.BattleData
  local phaseTrace, spawnTrace, advanceTrace = {}, {}, {}
  local origUpdate, origAdd, origSpawn = control.UpdateProcess, world.AddUnit, env.BattleAction.DealWorldBossSummon
  local function phaseSnapshot()
    local id = data.worldBossPhase
    if id == nil then return end
    local prev = phaseTrace[#phaseTrace]
    if prev and prev.phaseId == id then return end
    local right = {}
    for _, unit in ipairs(world.GetTempAliveUnitList()) do
      if unit.camp == env.BATTLE_CAMP_FLAG.RIGHT and not unit.summonId then
        right[#right + 1] = {uid=unit.uid, id=unit.id, pos=unit.positionIndex, hp=unit:GetHp(),
                            maxHp=unit:GetAttr(env.ATTR_ENUM.max_hp),
                            atk=unit:GetAttr(env.ATTR_ENUM.atk), def=unit:GetAttr(env.ATTR_ENUM.def)}
      end
    end
    phaseTrace[#phaseTrace+1] = {phaseId=id, frame=control.curFixedFrame, phaseFrames=data.worldBossPhaseTotalFrame,
                                remain=data.worldBossPhaseRemainFrame, right=right}
  end
  world.AddUnit = function(params, ...)
    local unit = origAdd(params, ...)
    if unit.summonId then
      spawnTrace[#spawnTrace+1] = {frame=control.curFixedFrame, phaseId=data.worldBossPhase, uid=unit.uid,
                                  camp=unit.camp, id=unit.id, summonId=unit.summonId, pos=unit.positionIndex}
    end
    return unit
  end
  env.BattleAction.DealWorldBossSummon = function(...)
    local pending = {}
    for _, row in ipairs(data.worldBossPhaseSpawnList) do
      if not row.alreadyDeal and row.spawnFrame == control.curFixedFrame then
        pending[#pending+1] = row
      end
    end
    origSpawn(...)
    for _, row in ipairs(pending) do
      assert(row.alreadyDeal)
      advanceTrace[#advanceTrace+1] = {frame=control.curFixedFrame, phaseId=data.worldBossPhase,
                                      group=row.spawnConfig.summon_group_id}
    end
  end
  local steps = 0
  control.UpdateProcess = function(...)
    phaseSnapshot()
    origUpdate(...)
    phaseSnapshot()
    steps = steps+1
    assert(steps <= 12000 and control.curFixedFrame <= 5400, "runaway fixed-step loop")
  end
  return phaseTrace, spawnTrace, advanceTrace, function() return steps end
end

local function battle(env, input, sliced)
  local runInput = copy(input)
  local original = json(input)
  local phaseTrace, spawnTrace, advanceTrace, steps = observe(env)
  local began, maxBatch, batches = os.clock(), 0, 0
  local function watchdog()
    if os.clock() - began > 45 then error("host time budget at frame " .. tostring(env.BattleControl.curFixedFrame)) end
  end
  local function begin()
    env.BattleMgr.InitBattle({initData=runInput}, true, false)
  end
  if sliced then
    local control, scene = env.BattleControl, env.BattleScene
    control.Start = function(delayClearScene)
      assert(delayClearScene)
      scene.DealPreBattle()
      while not control.isOver do
        for _ = 1, 32 do
          control.UpdateProcess()
          if control.isOver then break end
        end
        if not control.isOver then coroutine.yield() end
      end
    end
    local worker = coroutine.create(begin)
    debug.sethook(worker, watchdog, "", 50000)
    while coroutine.status(worker) ~= "dead" do
      local t = os.clock()
      local ok, err = coroutine.resume(worker)
      if not ok then error(debug.traceback(worker, err), 0) end
      batches = batches + 1
      maxBatch = math.max(maxBatch, os.clock() - t)
      checkIsolation()
    end
    debug.sethook(worker)
  else
    debug.sethook(watchdog, "", 50000)
    local ok, err = xpcall(begin, debug.traceback)
    debug.sethook()
    if not ok then error(err, 0) end
  end
  local result = copy(assert(env.MessageSendToGameServer))
  local complete = result.battleData
  assert(complete.totalDamage == env.BattleData.leftTotalDamage)
  local alive, rightAlive, leftSum, rightSum, recordSkills = 0,0,0,0,0
  for _, item in ipairs(complete.teamState1.cardStates) do if item.hp > 0 then alive = alive+1 end end
  for _, item in ipairs(complete.teamState2.cardStates) do if item.hp > 0 then rightAlive = rightAlive+1 end end
  for _, item in ipairs(complete.unitDamage) do
    if item.camp == env.BATTLE_CAMP_FLAG.LEFT then leftSum = leftSum+item.damage else rightSum = rightSum+item.damage end
  end
  for _, item in ipairs(complete.unitRecords) do recordSkills = recordSkills + #item.skillInfos end
  local summary = {elapsedSec=os.clock()-began, maxBatch=maxBatch, batches=batches, steps=steps(), lastFrame=complete.totalFrame,
                   aliveLeft=alive, aliveRight=rightAlive, totalDamage=complete.totalDamage, leftUnitDamage=leftSum,
                   rightUnitDamage=rightSum, unitDamage=#complete.unitDamage, skillInfos=#complete.skillInfos,
                   unitRecords=#complete.unitRecords, unitRecordSkills=recordSkills, win=result.win, abort=result.abort,
                   killMobCount=complete.killMobCount, manuallySkillDamage=#complete.manuallySkillDamage,
                   phases=phaseTrace, summons=spawnTrace, spawnGroups=advanceTrace}
  assert(json(runInput) == original and json(input) == original, "input mutated")
  env.MessageSendToGameServer = nil
  env.BattleScene.Clear()
  return result, summary
end

math.randomseed(4255, 10033)
local first, second = math.random(), math.random()
math.randomseed(4255, 10033)
assert(math.random() == first)
local env = environment()
local label = mode
if mode == "schema" then
  local file = assert(io.open(work .. "/original-schema.proto", "wb"))
  file:write(assert(env.Proto.Schema))
  file:close()
elseif mode == "candidates" then
  print("card catalog rows", #candidates(env))
else
  local phase = assert(tonumber(phaseArgument))
  local title = strength .. "-phase" .. phase
  label = title
  local input = makeInit(env, strength, phase)
  save(title .. "-input", input)
  local result, summary = battle(env, input, false)
  local comparable = json(result)
  local private = environment()
  for _, key in ipairs(observed) do
    if type(env[key]) == "table" then
      assert(type(private[key]) == "table" and not rawequal(env[key], private[key]) and not rawequal(env[key], _G[key]), key)
    end
  end
  local batched, sliced = battle(private, input, true)
  assert(comparable == json(batched), "sliced result differs from synchronous original")
  assert(json(summary.phases) == json(sliced.phases) and json(summary.summons) == json(sliced.summons))
  save(title .. "-result", result)
  save(title .. "-trace", {sync=summary,sliced=sliced})
  print(title, "frames=" .. summary.lastFrame, "stages=" .. #summary.phases,
        "groups=" .. #summary.spawnGroups, "summons=" .. #summary.summons,
        "left=" .. summary.aliveLeft, "right=" .. summary.aliveRight, "damage=" .. summary.totalDamage,
        "unitDamageSum=" .. summary.leftUnitDamage, "steps=" .. summary.steps,
        "sync=" .. summary.elapsedSec, "slices=" .. sliced.batches, "sliced=" .. sliced.elapsedSec)
end
assert(math.random() == second, "host random stream changed")
checkIsolation()
writeModules(label)
print("WORLD_BOSS_PRIVATE_ORIGINAL_OK")
