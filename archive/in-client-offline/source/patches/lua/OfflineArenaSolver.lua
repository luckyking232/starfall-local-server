local moduleIndex = require("OfflineArenaModules")

local Solver = {}
local ARENA = 5
local MAX_FRAMES = 5400 -- Frozen BaseFixed[70010113].
local MAX_UPDATES = 9000 -- Work guard includes original updates that do not advance the frame.
local MAX_INT32 = 0x7fffffff
local MIN_ENTITY_UID = 10000 -- The original GetUnitByUid routes smaller UIDs to map grids.
local allowedModules = {}
for name in (moduleIndex.logic .. " " .. moduleIndex.config):gmatch("%S+") do allowedModules[name] = true end
for index in moduleIndex.monsterParts:gmatch("%d+") do allowedModules["BaseMonsterPart" .. index] = true end

local function finite(value)
  return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function integer(value, minimum, maximum)
  return math.type(value) == "integer" and value >= minimum and (not maximum or value <= maximum)
end

local function copyPure(value)
  local visiting, entries, bytes = {}, 0, 0
  local function copy(node, depth)
    local kind = type(node)
    if kind == "string" then
      bytes = bytes + #node
      assert(bytes <= 8 * 1024 * 1024, "pure battle data exceeds its byte limit")
      return node
    end
    if kind == "table" then
      assert(depth <= 64, "battle data exceeds its depth limit")
      assert(getmetatable(node) == nil, "battle data has a metatable")
      assert(not visiting[node], "cyclic battle data")
      visiting[node] = true
      local result = {}
      for key, item in next, node do
        entries = entries + 1
        assert(entries <= 200000, "pure battle data exceeds its entry limit")
        assert(type(key) ~= "table", "battle data requires pure scalar keys")
        result[copy(key, depth + 1)] = copy(item, depth + 1)
      end
      visiting[node] = nil
      return result
    end
    assert(kind == "nil" or kind == "boolean" or finite(node), "battle data requires pure finite values")
    return node
  end
  return copy(value, 1)
end

local function arrayLength(value, label, allowEmpty)
  assert(type(value) == "table", label .. " must be an array")
  local length = #value
  assert(length > 0 or allowEmpty, label .. " must not be empty")
  local count = 0
  for key in next, value do
    assert(integer(key, 1, length), label .. " must be a dense array")
    count = count + 1
  end
  assert(count == length, label .. " must be a dense array")
  return length
end

local function validateTeam(team, name, units, allowEmpty)
  assert(type(team) == "table" and integer(team.uin, 0), name .. " requires an int64 uin")
  for index = 1, arrayLength(team.unitList, name .. ".unitList", allowEmpty) do
    local unit = team.unitList[index]
    assert(type(unit) == "table" and integer(unit.uid, MIN_ENTITY_UID), name .. " unit requires an int64 uid outside the grid range")
    assert(not units[unit.uid], "duplicate battle unit uid")
    units[unit.uid] = true
    assert(unit.uin == nil or integer(unit.uin, 0), name .. " unit requires an int64 uin")
    assert(integer(unit.id, 1, MAX_INT32) and integer(unit.pos, 1, MAX_INT32), name .. " unit requires id and pos")
  end
end

local function validateInput(data)
  assert(type(data) == "table" and data.sceneType == ARENA, "unsupported arena sceneType")
  assert(integer(data.seqId, 1), "arena seqId must be a positive int64")
  assert(integer(data.stageId, 0, MAX_INT32), "invalid arena stageId")
  assert(integer(data.mapId, 1, MAX_INT32), "invalid arena mapId")
  assert(data.enemyUin == nil or integer(data.enemyUin, 0), "arena enemyUin must be an int64")
  for index = 1, arrayLength(data.randomSeeds, "randomSeeds", false) do
    assert(integer(data.randomSeeds[index], -0x80000000, MAX_INT32), "randomSeeds entries must be int32")
  end
  local units = {}
  validateTeam(data.actorLeft, "actorLeft", units, false)
  validateTeam(data.actorRight, "actorRight", units, false)
  if data.neutral ~= nil then validateTeam(data.neutral, "neutral", units, true) end
end

local function library(base, names)
  local result = {}
  if base == nil then return result end
  for name in names:gmatch("%S+") do result[name] = base[name] end
  return result
end

local function rejectRandom()
  error("private arena math.random requires the original explicit seed path", 0)
end

local function privateEnvironment(readModule, now, stats)
  local env = {
    assert = assert, error = error, ipairs = ipairs, next = next, pairs = pairs, pcall = pcall,
    rawequal = rawequal, rawget = rawget, rawset = rawset, select = select, setmetatable = setmetatable,
    getmetatable = function(value) if type(value) == "table" then return getmetatable(value) end end,
    tonumber = tonumber, tostring = tostring, type = type, xpcall = xpcall, _VERSION = _VERSION,
    math = library(math, "abs acos asin atan ceil cos deg exp floor fmod huge log max maxinteger min mininteger modf pi rad sin sqrt tan tointeger type ult"),
    string = library(string, "byte char find format gmatch gsub len lower match pack packsize rep reverse sub unpack upper"),
    table = library(table, "concat insert move pack remove sort unpack"),
    utf8 = library(utf8, "char charpattern codes codepoint len offset"),
    package = {loaded = {}}, os = {clock = now}, IsBattleServer = true, IsBattleTest = false,
  }
  env._G = env
  env.math.random, env.math.randomseed = rejectRandom, rejectRandom

  local loading = {}
  local loaded = env.package.loaded
  function env.require(name)
    assert(type(name) == "string" and allowedModules[name], "unindexed private arena module " .. tostring(name))
    if loaded[name] ~= nil and loaded[name] ~= false then return loaded[name] end
    assert(not loading[name], "recursive private arena module " .. name)
    loading[name] = true
    local began = now()
    local read, payload = pcall(readModule, name)
    stats.loadSeconds = stats.loadSeconds + (now() - began)
    if not read then error("cannot read private module " .. name .. ": " .. tostring(payload), 0) end
    assert(type(payload) == "string", "missing private module " .. name)
    assert(payload:sub(1, 4) == "\27Lua", "expected binary private module " .. name)
    began = now()
    local chunk, loadError = load(payload, "@arena/" .. name .. ".lua", "b", env)
    stats.loadSeconds = stats.loadSeconds + (now() - began)
    assert(chunk, "cannot load private module " .. name .. ": " .. tostring(loadError))
    local result = chunk(name)
    loading[name] = nil
    stats.moduleCount = stats.moduleCount + 1
    if result ~= nil then loaded[name] = result end
    if loaded[name] == nil then loaded[name] = true end
    return loaded[name]
  end

  env.require("Util")
  env.require("Proto")
  assert(env.ProtoEnum.SCENE_TYPE.ARENA == ARENA, "arena enum differs from the frozen protocol")
  env.require("GlobalConst")
  env.TableData = env.require("TableData")
  -- Android config shards are lazy, while the original server branch assumes merged tables.
  local originalGetConfig = env.TableData.GetConfig
  env.TableData.GetConfig = function(id, name, noPrint)
    local result = originalGetConfig(id, name, noPrint)
    if result ~= nil then return result end
    local config = env.TableData.GetTable(name)
    if not config.step or type(id) ~= "number" or id < config.minId or id > config.maxId then return nil end
    local index = math.floor((id - config.minId) / config.step)
    local part = name .. "Part" .. tostring(index)
    if not allowedModules[part] or config.requiredSplitTable[index] then return nil end
    env.require(part)
    for key, row in pairs(assert(env[part], "missing config rows in " .. part)) do config[key] = row end
    env[part], loaded[part] = nil, nil
    config.requiredSplitTable[index] = true
    return config[id]
  end
  env.MathUtil = env.require("MathUtil")
  env.NumberUtil = env.require("NumberUtil")
  env.StringUtil = env.require("StringUtil")
  env.require("ActorScriptList")
  env.require("CardScriptList")
  env.require("BattleScriptList")
  return env
end

local modifierTables = {allSealIds = "BaseSeal", attrItemIds = "BaseItem", badgeSuitIds = "BaseBadgeSuit"}
local bigSealTables = {"BaseSealBigLevelUp", "BaseSealBigQualityUp", "BaseSealBigAddUp"}

local function validateBigSeals(values, tableData)
  if values == nil or arrayLength(values, "sealBigAttrs", true) == 0 then return end
  local jobs = {}
  for _, row in pairs(tableData.GetTable("BaseSealJob")) do jobs[row.job] = row.seal_big_id end
  for _, entry in ipairs(values) do
    assert(type(entry) == "string", "invalid arena sealBigAttrs entry")
    local job, level, quality, addUp = entry:match("^(%d+):(%d+):(%d+):(%d+)$")
    local indices = {tonumber(level), tonumber(quality), tonumber(addUp)}
    for field = 1, #bigSealTables do
      assert(integer(indices[field], 0, 999), "invalid arena sealBigAttrs entry " .. entry)
    end
    local seal = jobs[tonumber(job)]
    assert(seal, "unknown arena sealBigAttrs job " .. job)
    -- The original skips growth for the all-zero empty row. Other rows use three-digit subkeys.
    if indices[1] ~= 0 or indices[2] ~= 0 or indices[3] ~= 0 then
      for field, name in ipairs(bigSealTables) do
        local id = seal * 1000 + indices[field]
        assert(tableData.GetConfig(id, name), "missing arena config " .. name .. " " .. id)
      end
    end
  end
end

local function validateModifiers(owner, tableData)
  local config = tableData.GetConfig
  for key, name in pairs(modifierTables) do
    local values = owner[key]
    if values ~= nil then
      for index = 1, arrayLength(values, key, true) do
        local id = values[index]
        assert(integer(id, 1, MAX_INT32) and config(id, name), "missing arena config " .. name .. " " .. tostring(id))
      end
    end
  end
  local handbook = owner.handBookGrowId
  if handbook ~= nil and handbook ~= 0 then
    assert(integer(handbook, 1, MAX_INT32) and config(handbook, "BaseCardHandBookGrow"),
      "missing arena config BaseCardHandBookGrow " .. tostring(handbook))
  end
  validateBigSeals(owner.sealBigAttrs, tableData)
end

local function validateTeamModifiers(team, tableData)
  validateModifiers(team, tableData)
  for _, unit in ipairs(team.unitList) do validateModifiers(unit, tableData) end
end

local function initialize(env, input)
  local tableData = env.TableData
  local config = tableData.GetConfig
  assert(not config(input.stageId, "BaseStage"), "arena stageId resolves to an ordinary stage")
  assert(config(input.mapId, "BaseArenaMap"), "missing arena config BaseArenaMap " .. input.mapId)
  validateTeamModifiers(input.actorLeft, tableData)
  validateTeamModifiers(input.actorRight, tableData)
  if input.neutral then validateTeamModifiers(input.neutral, tableData) end

  -- AddUnit writes its UID map immediately after the original constructor returns.
  local originalNewUnit = env.BattleUnit.NewUnit
  env.BattleUnit.NewUnit = function(data)
    local unit = originalNewUnit(data)
    if unit.uid >= MIN_ENTITY_UID and env.BattleScene.GetUnitByUid(unit.uid) ~= nil then
      error("arena unit uid collision: " .. tostring(unit.uid), 0)
    end
    return unit
  end

  local control = env.BattleControl
  local entered = false
  control.Start = function(delayClearScene)
    assert(delayClearScene == true and not entered, "unexpected private arena Start parameters")
    entered = true
    env.BattleScene.DealPreBattle()
  end
  -- The original server's InitBattle returns directly after StartBattle.
  env.BattleMgr.InitBattle({initData = input}, true, false)
  assert(entered, "original arena Start was not called")
end

local function errorMessage(value)
  if type(value) == "string" then return value end
  return "private arena raised a non-string error"
end

function Solver.new(options)
  assert(type(options) == "table" and type(options.read_module) == "function" and type(options.clock) == "function",
    "arena solver requires read_module and a monotonic clock")
  local readModule, clock = options.read_module, options.clock
  local solver, active = {}, nil

  function solver.start(initData)
    local task, status, result, failure = {}, "pending", nil, nil
    local stats = {steps = 0, frame = 0, batches = 0, moduleCount = 0,
      inputSeconds = 0, initSeconds = 0, loadSeconds = 0, cleanupSeconds = 0, maxStepSeconds = 0, maxBatchSeconds = 0}
    local runtime, input, lastTime
    local initialized, running, cancelReason = false, false, nil

    local function now()
      local value = clock()
      assert(finite(value) and (not lastTime or value >= lastTime), "arena clock must be finite and monotonic")
      lastTime = value
      return value
    end

    local function snapshot()
      return {status = status, error = failure, result = copyPure(result), stats = copyPure(stats)}
    end

    local function terminal(nextStatus, message, completed)
      local env = runtime
      runtime, input, initData = nil, nil, nil
      if env then
        local measured, start = pcall(now)
        local ok, err = true, nil
        env.MessageSendToGameServer = nil
        if initialized then ok, err = pcall(env.BattleScene.Clear) end
        local timed, stop = pcall(now)
        if timed and measured then stats.cleanupSeconds = stop - start end
        if nextStatus == "complete" and (not ok or not timed or not measured) then
          local reason = not ok and err or (not measured and start or stop)
          nextStatus, message, completed = "failed", "arena cleanup: " .. errorMessage(reason), nil
        end
      end
      status, failure, result = nextStatus, message, completed
      if active == task then active = nil end
    end

    local function advance(budget, began)
      assert(type(budget) == "table", "arena step budget must be a table")
      local maxSteps, maxSeconds = budget.maxSteps, budget.maxSeconds
      if maxSteps == nil then maxSteps = 32 end
      if maxSeconds == nil then maxSeconds = 0.01 end
      assert(integer(maxSteps, 1) and finite(maxSeconds) and maxSeconds > 0, "invalid arena step budget")

      if not runtime then
        local initializedOK, initError = pcall(function()
          runtime = privateEnvironment(readModule, now, stats)
          initialize(runtime, input)
          initialized = true
          input = nil
        end)
        stats.initSeconds = now() - began
        if not initializedOK then error(initError, 0) end
        if cancelReason or stats.initSeconds >= maxSeconds then return nil end
      end

      local control = runtime.BattleControl
      for _ = 1, maxSteps do
        if cancelReason then return nil end
        assert(stats.steps < MAX_UPDATES, "arena exceeded the original update work guard")
        local frameStart = now()
        local updated, updateError = pcall(control.UpdateProcess)
        local frameEnd = now()
        stats.maxStepSeconds = math.max(stats.maxStepSeconds, frameEnd - frameStart)
        stats.steps, stats.frame = stats.steps + 1, control.curFixedFrame
        if not updated then error(updateError, 0) end
        assert(stats.frame <= MAX_FRAMES, "arena exceeded the original frame work guard")
        if control.isOver then
          local outcome = runtime.MessageSendToGameServer
          assert(type(outcome) == "table" and type(outcome.win) == "boolean" and type(outcome.battleData) == "table",
            "original arena did not produce MessageSendToGameServer")
          return copyPure(outcome)
        end
        if frameEnd - began >= maxSeconds then return nil end
      end
    end

    function task.step(budget)
      if status ~= "pending" or running then return snapshot() end
      running = true
      stats.batches = stats.batches + 1
      local began
      local ok, completed = pcall(function()
        began = now()
        return advance(budget == nil and {} or budget, began)
      end)
      if cancelReason then
        terminal("cancelled", cancelReason)
      elseif not ok then
        terminal("failed", errorMessage(completed))
      elseif completed then
        terminal("complete", nil, completed)
      end
      if began then stats.maxBatchSeconds = math.max(stats.maxBatchSeconds, lastTime - began) end
      running = false
      return snapshot()
    end

    function task.cancel(reason)
      if status == "pending" then
        cancelReason = cancelReason or (type(reason) == "string" and reason:sub(1, 512) or "arena cancelled")
        if not running then
          running = true
          terminal("cancelled", cancelReason)
          running = false
        end
      end
      return snapshot()
    end

    if active then
      terminal("failed", "arena solver busy")
      return task
    end
    active = task
    running = true
    local ok, validationError = pcall(function()
      local began = now()
      input = copyPure(initData)
      validateInput(input)
      stats.inputSeconds = now() - began
    end)
    initData = nil
    if cancelReason then terminal("cancelled", cancelReason)
    elseif not ok then terminal("failed", errorMessage(validationError)) end
    running = false
    return task
  end
  return solver
end

return Solver
