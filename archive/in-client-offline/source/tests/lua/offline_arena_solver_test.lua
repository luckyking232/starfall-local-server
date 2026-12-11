local root, mode, modules = ...
package.path = root .. "/patches/lua/?.lua;" .. package.path
local Solver = require("OfflineArenaSolver")

local function bytes(path)
  local file = assert(io.open(path, "rb"))
  local data = file:read("a")
  file:close()
  return data
end

local function eq(actual, expected, label)
  assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function same(left, right, label)
  if type(left) ~= "table" or type(right) ~= "table" then
    eq(left, right, label)
    return
  end
  for key, value in pairs(left) do same(value, right[key], label .. "." .. tostring(key)) end
  for key in pairs(right) do assert(left[key] ~= nil, label .. " has unexpected key " .. tostring(key)) end
end

local function readModule(name)
  local file = io.open(modules .. "/" .. name .. ".lua", "rb")
  if not file then return nil end
  local data = file:read("a")
  file:close()
  return data
end

local UID = 9007199254741001
local function minimal()
  return {
    seqId = UID, sceneType = 5, stageId = 2, limitFrame = 5400,
    mapId = 50301101, randomSeeds = {1, 2, 3}, enemyUin = UID + 1,
    actorLeft = {uin = UID, unitList = {{uid = UID + 3, uin = UID, id = 10000101, pos = 603}}},
    actorRight = {uin = UID + 1, unitList = {{uid = UID + 4, uin = UID + 1, id = 10000101, pos = 1203}}},
    neutral = {uin = 0, unitList = {}},
  }
end

local function failed(task, reason, budget)
  local state = task.step(budget)
  eq(state.status, "failed", reason)
  assert(type(state.error) == "string" and state.error:find(reason, 1, true), tostring(state.error))
  assert(state.result == nil)
  same(state, task.step(), "stable failure")
  return state
end

local function finish(task, budget)
  local state, previous = nil, 0
  for _ = 1, 10000 do
    state = task.step(budget)
    assert(state.stats.steps >= previous)
    assert(state.stats.steps - previous <= budget.maxSteps)
    previous = state.stats.steps
    if state.status ~= "pending" then break end
  end
  assert(state.status == "complete", tostring(state.error or state.status))
  return state
end

if mode == "boundary" then
  local reads = 0
  local solver = Solver.new({read_module = function() reads = reads + 1 end, clock = os.clock})
  for _, case in ipairs({
    {"sceneType", function(input) input.sceneType = 1 end},
    {"randomSeeds", function(input) input.randomSeeds = {} end},
    {"randomSeeds", function(input) input.randomSeeds = {[1] = 1, [3] = 3} end},
    {"uid", function(input) input.actorLeft.unitList[1].uid = 9999 end},
    {"uid", function(input) input.actorLeft.unitList[1].uid = UID + 0.0 end},
    {"uid", function(input) input.actorLeft.unitList[1].uid = input.actorRight.unitList[1].uid end},
    {"metatable", function(input) setmetatable(input.actorLeft, {}) end},
    {"cyclic", function(input) input.actorLeft.self = input end},
    {"pure", function(input) input.a = function() end end},
    {"pure", function(input) input.a = 0 / 0 end},
    {"pure", function(input) input[{}] = true end},
    {"depth", function(input)
      local node = input
      for _ = 1, 70 do node.next = {}; node = node.next end
    end},
  }) do
    local input = minimal()
    case[2](input)
    failed(solver.start(input), case[1])
  end
  eq(reads, 0, "invalid input did not open assets")
  local cancelled = solver.start(minimal())
  local state = cancelled.cancel("slot closed")
  eq(state.status, "cancelled", "cancel before initialization")
  eq(state.error, "slot closed", "cancellation reason")
  same(state, cancelled.step(), "stable cancellation")
  eq(reads, 0, "cancel before initialization did not open assets")
  failed(solver.start(minimal()), "missing private module")
  print("ARENA_SOLVER_BOUNDARY_OK")
  return
end

local configEnv = {}
assert(load(assert(readModule("BaseArenaLevel")), nil, "b", configEnv))()
assert(load(assert(readModule("BaseCard")), nil, "b", configEnv))()
local config = configEnv.BaseArenaLevel[50300101]
local seedFixture = assert(loadfile(root .. "/patches/lua/OfflineBattleFixture.lua", "t", {}))()
local function fixture(seq, left, right)
  local input = minimal()
  input.seqId = seq
  input.randomSeeds = seedFixture.initData.randomSeeds
  input.simulate = true
  for _, row in ipairs({{input.actorLeft, left, true}, {input.actorRight, right, false}}) do
    local team, level, mirror = row[1], row[2], row[3]
    team.unitList = {}
    team.burstId, team.leaderCardId = 1001, config.card_list[1]
    team.burstOrderSetting, team.allSealIds, team.sealBigAttrs, team.attrItemIds = {}, {}, {}, {}
    for index, id in ipairs(config.card_list) do
      local pos = config.card_site[index]
      if mirror then pos = (18 - pos // 100) * 100 + pos % 100 end
      team.unitList[index] = {
        uid = team.uin * 10 + index, uin = team.uin, id = id, pos = pos, level = level,
        quality = 0, grade = 0, fashionId = configEnv.BaseCard[id].fashion_id, skillLevels = {},
        badgeSuitIds = {}, badgeAttributes = {},
      }
    end
  end
  return input
end

local function newSolver(reader, clock)
  return Solver.new({read_module = reader or readModule, clock = clock or os.clock})
end

local function originalSynchronous(input, monsterPart)
  local env = {IsBattleServer = true, IsBattleTest = false, package = {loaded = {}}, os = {clock = os.clock}}
  env._G = env
  for _, name in ipairs({"assert", "error", "ipairs", "next", "pairs", "pcall", "rawequal", "rawget", "rawset",
    "select", "setmetatable", "getmetatable", "tonumber", "tostring", "type", "xpcall", "_VERSION"}) do
    env[name] = _G[name]
  end
  for _, name in ipairs({"math", "string", "table", "utf8"}) do
    env[name] = {}
    for key, value in pairs(_G[name]) do env[name][key] = value end
  end
  env.math.random = function() error("unexpected original RNG") end
  env.math.randomseed = env.math.random
  function env.require(name)
    local loaded = env.package.loaded
    if loaded[name] ~= nil then return loaded[name] end
    local original = assert(load(assert(readModule(name)), "@sync/" .. name, "b", env))
    loaded[name] = original() or true
    return loaded[name]
  end
  for _, name in ipairs({"Util", "Proto", "GlobalConst"}) do env.require(name) end
  for _, name in ipairs({"TableData", "MathUtil", "NumberUtil", "StringUtil"}) do env[name] = env.require(name) end
  for _, name in ipairs({"ActorScriptList", "CardScriptList", "BattleScriptList"}) do env.require(name) end
  if monsterPart then
    -- The original server consumes merged config tables. Supply the original Android shard rows.
    local rootConfig = env.TableData.GetTable("BaseMonster")
    env.require(monsterPart)
    for key, row in pairs(assert(env[monsterPart])) do rootConfig[key] = row end
  end
  env.BattleMgr.InitBattle({initData = input}, true, false)
  return assert(env.MessageSendToGameServer)
end

local batch = {maxSteps = 32, maxSeconds = 0.01}
local whole = {maxSteps = 9000, maxSeconds = 20}
local function campDamage(data)
  local damage = {[1] = 0, [2] = 0}
  for _, unit in ipairs(data.unitDamage) do damage[unit.camp] = damage[unit.camp] + unit.damage end
  return damage
end

local function verify(state, won, frames, damageLeft, damageRight)
  local data = state.result.battleData
  eq(state.result.win, won, "original win")
  eq(data.totalFrame, frames, "original frames")
  eq(#data.teamState1.cardStates, 4, "left cards")
  eq(#data.teamState2.cardStates, 4, "right cards")
  eq(#data.unitRecords, 8, "unit records")
  eq(#data.skillInfos, 4, "burst records")
  local damage = campDamage(data)
  eq(damage[1], damageLeft, "left damage")
  eq(damage[2], damageRight, "right damage")
end

if mode == "real" then
  local originalGlobals, originalLoaded, originalLibraries = {}, {}, {}
  for key, value in pairs(_G) do originalGlobals[key] = value end
  for key, value in pairs(package.loaded) do originalLoaded[key] = value end
  for _, key in ipairs({"math", "string", "table", "utf8"}) do
    originalLibraries[key] = {}
    for name, value in pairs(_G[key]) do originalLibraries[key][name] = value end
  end
  math.randomseed(12345, 87654)
  local expectedRandom = math.random()
  math.randomseed(12345, 87654)

  local fighter = newSolver()
  local input = fixture(UID, 40, 1)
  local staged = fighter.start(input)
  failed(fighter.start(input), "solver busy")
  input.actorLeft.unitList[1].level = 1
  local win = finish(staged, batch)
  verify(win, true, 1271, 5055, 2377)
  eq(win.result.battleData.initData.actorLeft.unitList[1].uid, UID * 10 + 1, "exact high UID")
  eq(win.result.battleData.initData.seqId, UID, "exact sequence")
  eq(math.type(win.result.battleData.initData.seqId), "integer", "sequence representation")
  local loss = finish(fighter.start(fixture(UID + 1, 1, 40)), whole)
  verify(loss, false, 1270, 2365, 5055)

  input = fixture(UID, 40, 1)
  local repeated = finish(fighter.start(input), whole)
  same(input, fixture(UID, 40, 1), "input unchanged")
  same(repeated.result, win.result, "complete synchronous/batch win")
  same(originalSynchronous(fixture(UID, 40, 1)), win.result, "complete unmodified original Start win")
  same(originalSynchronous(fixture(UID + 1, 1, 40)), loss.result, "complete unmodified original Start loss")
  local independent = newSolver()
  local batchLoss = finish(independent.start(fixture(UID + 1, 1, 40)), batch)
  same(batchLoss.result, loss.result, "complete synchronous/batch loss")
  same(finish(independent.start(input), batch).result, win.result, "independent win")
  eq(win.stats.steps, repeated.stats.steps, "batch does not skip original updates")
  eq(win.stats.frame, 1271, "last original frame")
  assert(win.stats.initSeconds > 0 and win.stats.loadSeconds > 0 and win.stats.cleanupSeconds >= 0)
  assert(win.stats.moduleCount >= 66 and win.stats.maxStepSeconds > 0 and win.stats.maxBatchSeconds > 0)
  win.result.battleData.initData.seqId = 0
  eq(staged.step().result.battleData.initData.seqId, UID, "terminal result is detached")
  eq(math.random(), expectedRandom, "host RNG unchanged")
  for key, value in pairs(originalGlobals) do eq(_G[key], value, "host global " .. key) end
  for key in pairs(_G) do assert(originalGlobals[key] ~= nil, "host global added " .. key) end
  for key, value in pairs(originalLoaded) do eq(package.loaded[key], value, "package.loaded " .. key) end
  for key in pairs(package.loaded) do assert(originalLoaded[key] ~= nil, "host package added " .. key) end
  for key, original in pairs(originalLibraries) do same(_G[key], original, "host " .. key) end

  local protoEnv = {setmetatable = setmetatable}
  local originalProto = assert(load(assert(readModule("Proto")), nil, "b", protoEnv))()
  local parser = dofile(root .. "/outputs/game-source-134405/Protoc.lua")
  local pb, protoc = dofile(root .. "/tests/lua/music_host_pb.lua")(parser)
  assert(protoc:load(originalProto.Schema))
  local result = staged.step().result
  local decoded = pb.decode("BattleCompleteData", pb.encode("BattleCompleteData", result.battleData))
  eq(decoded.initData.seqId, UID, "schema int64 sequence")
  eq(decoded.initData.actorLeft.uin, UID, "schema int64 team UIN")
  eq(decoded.initData.actorLeft.unitList[1].uid, UID * 10 + 1, "schema int64 input UID")
  eq(decoded.unitRecords[1].uid, result.battleData.unitRecords[1].uid, "schema int64 record UID")
  print("ARENA_SOLVER_REAL_OK win=1271 loss=1270 int64=exact")
  return
end

if mode == "uid-collision" then
  local function summonFight(rightUID)
    local input = fixture(UID, 40, 40)
    local unit = input.actorLeft.unitList[1]
    unit.id = 10000204
    unit.fashionId = configEnv.BaseCard[unit.id].fashion_id
    unit.skillLevels = {{skillId = 41012204, level = 1}}
    if rightUID then input.actorRight.unitList[1].uid = rightUID end
    return input
  end
  local solver = newSolver()
  local control = finish(solver.start(summonFight()), batch).result
  eq(control.win, true, "uncollided original summon result")
  eq(control.battleData.totalFrame, 1034, "uncollided original summon frames")
  local damage = campDamage(control.battleData)
  eq(damage[1], 7327, "uncollided left damage")
  eq(damage[2], 2742, "uncollided right damage")
  same(control, originalSynchronous(summonFight(), "BaseMonsterPart500"), "original summon full output")

  local colliding = summonFight(110009)
  local nativeCollision = originalSynchronous(summonFight(110009), "BaseMonsterPart500")
  eq(nativeCollision.win, false, "frozen original overwrites the summon target")
  eq(nativeCollision.battleData.totalFrame, 2508, "frozen original corrupted frames")
  local corruptDamage = campDamage(nativeCollision.battleData)
  eq(corruptDamage[1], 4242, "corrupted left damage")
  eq(corruptDamage[2], 7950, "corrupted right damage")
  local paused = solver.start(colliding)
  local rejected = failed(paused, "arena unit uid collision: 110009", whole)
  eq(rejected.stats.frame, 1, "collision fails at the creating frame")
  same(finish(solver.start(summonFight()), batch).result, control, "fresh solve after the collision")

  local function legalLowUid()
    local input = fixture(UID, 40, 1)
    input.actorRight.unitList[1].uid = 110009
    return input
  end
  same(finish(solver.start(legalLowUid()), batch).result, originalSynchronous(legalLowUid()),
    "same UID is valid when the original battle does not reuse it")
  print("ARENA_SOLVER_UID_COLLISION_OK")
  return
end

if mode == "seal-validation" then
  local function sealFight()
    local input = fixture(UID, 40, 40)
    local unit = input.actorLeft.unitList[1]
    unit.id = 10000116
    unit.fashionId = configEnv.BaseCard[unit.id].fashion_id
    unit.skillLevels = {{skillId = configEnv.BaseCard[unit.id].special_skill, level = 1}}
    return input
  end
  local solver = newSolver()
  for _, case in ipairs({
    {{"999:1:0:0"}, "unknown arena sealBigAttrs job 999"},
    {{"3:0:0:0"}, "unknown arena sealBigAttrs job 3"},
    {{"1:1:0"}, "invalid arena sealBigAttrs entry"},
    {{"1:1:1.0:0"}, "invalid arena sealBigAttrs entry"},
    {{"1:1001:0:0"}, "invalid arena sealBigAttrs entry"},
    {{"1:999:0:0"}, "missing arena config BaseSealBigLevelUp"},
    {{"1:1:999:0"}, "missing arena config BaseSealBigQualityUp"},
    {{"1:1:0:999"}, "missing arena config BaseSealBigAddUp"},
    {{"1:0:999:0"}, "missing arena config BaseSealBigQualityUp"},
  }) do
    local input = sealFight()
    input.actorLeft.sealBigAttrs = case[1]
    failed(solver.start(input), case[2], whole)
  end
  for _, seals in ipairs({
    {"1:0:0:0", "2:0:0:0", "4:0:0:0", "5:0:0:0"},
    {"1:1:0:0", "2:1:0:0", "4:15:1:1", "5:1:0:0"},
  }) do
    local input, originalInput = sealFight(), sealFight()
    input.actorLeft.sealBigAttrs, originalInput.actorLeft.sealBigAttrs = seals, seals
    same(finish(solver.start(input), batch).result, originalSynchronous(originalInput, "BaseMonsterPart2999"),
      "original seal full output")
  end
  print("ARENA_SOLVER_SEAL_VALIDATION_OK")
  return
end

if mode == "modifiers" then
  local visited = {}
  local fighter = newSolver(function(name)
    visited[name] = true
    return readModule(name)
  end)
  local input = fixture(UID, 40, 1)
  local left = input.actorLeft
  left.allSealIds = {21171101}
  left.sealBigAttrs = {"1:1:0:0", "2:1:0:0", "4:1:0:0", "5:1:0:0"}
  left.handBookGrowId = 24040101
  left.attrItemIds = {21151001}
  left.unitList[1].badgeSuitIds = {40007001}
  left.unitList[1].badgeAttributes = {"40000103:50:0"}
  local building = {uid = left.uin * 10 + 5, uin = left.uin, id = 13000001, pos = 102,
    level = 0, quality = 0, grade = 0, skillLevels = {}}
  table.insert(left.unitList, building)
  local outcome = finish(fighter.start(input), batch).result.battleData
  eq(#outcome.initData.actorLeft.unitList, 5, "building retained in original digest")
  eq(outcome.initData.actorLeft.unitList[5].uid, building.uid, "building UID retained")
  for _, name in ipairs({"BaseMonster", "BaseMonsterPart2999", "BaseItem", "BaseSeal", "BaseSealBigAddUp",
    "BaseSealBigLevelUp", "BaseSealBigQualityUp", "BaseCardHandBookGrow", "BaseBadgeSuit"}) do
    assert(visited[name], "original battle did not resolve " .. name)
  end
  left.handBookGrowId = 24040000
  failed(fighter.start(input), "missing arena config BaseCardHandBookGrow")
  local missing = newSolver(function(name) if name ~= "BaseMonsterPart2999" then return readModule(name) end end)
  left.handBookGrowId = 24040101
  failed(missing.start(input), "missing private module BaseMonsterPart2999")
  print("ARENA_SOLVER_MODIFIERS_OK")
  return
end

assert(mode == "failure", "unknown test mode")
local defect
local faultSource = bytes(root .. "/outputs/game-source-134405/BattleScriptList.lua") .. [[
  assert(_G._G == _G and getmetatable(_G) == nil)
  assert(getmetatable("") == nil and package.loaded.BattleControl ~= nil)
  assert(CS == nil and Net == nil and UIMgr == nil and io == nil and debug == nil and pb == nil)
  assert(ProtoEnum.SCENE_TYPE.ARENA == 5)
  local update = BattleControl.UpdateProcess
  BattleControl.UpdateProcess = function(...)
    update(...)
    error("injected original frame failure")
  end
]]
local fault = string.dump(assert(load(faultSource, "arena frame fault")))
local stalled = string.dump(assert(load(bytes(root .. "/outputs/game-source-134405/BattleScriptList.lua") ..
  "\nBattleControl.UpdateProcess = function() end", "arena stalled control")))
local fighter = newSolver(function(name)
  if name == "BaseSkill" and defect == "missing" then return nil end
  if name == "BaseSkill" and defect == "text" then return "error('text ran')" end
  if name == "BaseSkill" and defect == "bytecode" then return "\27Lua\0bad" end
  if name == "BattleScriptList" and defect == "frame" then return fault end
  if name == "BattleScriptList" and defect == "stall" then return stalled end
  return readModule(name)
end)
for _, case in ipairs({
  {"missing", "missing private module BaseSkill"},
  {"text", "binary private module BaseSkill"},
  {"bytecode", "load private module BaseSkill"},
  {"frame", "injected original frame failure"},
}) do
  defect = case[1]
  local active = fighter.start(fixture(UID, 40, 1))
  local state
  for _ = 1, 80 do
    state = active.step(batch)
    if state.status ~= "pending" then break end
  end
  eq(state.status, "failed", case[1])
  assert(state.error:find(case[2], 1, true), state.error)
  assert(state.result == nil)
  same(state, active.step(), "failed task remains terminal")
end
defect = "stall"
local stalledTask = fighter.start(fixture(UID, 40, 1))
eq(stalledTask.step(whole).stats.steps, 9000, "exact technical update cap")
failed(stalledTask, "original update work guard")
defect = nil
local cancelled = fighter.start(fixture(UID, 40, 1))
local state = cancelled.step({maxSteps = 1, maxSeconds = 20})
eq(state.status, "pending", "cancellable active task")
eq(state.stats.steps, 1, "exact one update in first step")
state = cancelled.cancel("closed")
eq(state.status, "cancelled", "active task cancelled")
local successor = fighter.start(fixture(UID, 40, 1))
same(state, cancelled.step(), "old cancelled task does not touch successor")
verify(finish(successor, batch), true, 1271, 5055, 2377)

local seconds = 0
local timed = newSolver(nil, function() seconds = seconds + 0.001; return seconds end)
local clockTask = timed.start(fixture(UID, 40, 1))
local first = clockTask.step({maxSteps = 9000, maxSeconds = 0.0001})
eq(first.status, "pending", "initialization respects the next frame boundary")
eq(first.stats.steps, 0, "initialization yields before the first frame")
local second = clockTask.step({maxSteps = 9000, maxSeconds = 0.0001})
eq(second.stats.steps, 1, "an oversize update completes before we yield")
local timedResult = finish(clockTask, whole)
verify(timedResult, true, 1271, 5055, 2377)
print("ARENA_SOLVER_RECOVERY_OK")
