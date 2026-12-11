-- Load in the running Android client after its native protobuf codec is initialized.
-- The caller owns scheduling and reporting. The runner never registers an update handler.
local function readBytes(path)
  local file, message = io.open(path, "rb")
  if not file then return nil, message end
  local data = file:read("a")
  file:close()
  return data
end

return function(options)
  local luaDir, assetDir = options.lua_dir, options.asset_dir
  local function readModule(name) return readBytes(assetDir .. "/" .. name .. ".lua") end
  local function source(name, env)
    local data = assert(readBytes(luaDir .. "/" .. name .. ".lua"))
    return assert(load(data, "@arena-probe/" .. name, "t", env))()
  end
  local index = source("OfflineArenaModules", {})
  local sourceEnv = setmetatable({require = function(name)
    assert(name == "OfflineArenaModules")
    return index
  end}, {__index = _G})
  local Solver = source("OfflineArenaSolver", sourceEnv)
  local solver = Solver.new({read_module = readModule, clock = options.clock})
  local config = {}
  for _, name in ipairs({"BaseArenaLevel", "BaseCard"}) do
    assert(load(assert(readModule(name)), "@arena-probe/config/" .. name, "b", config))()
  end
  local arena = assert(config.BaseArenaLevel[50300101])
  local seeds = source("OfflineBattleFixture", {}).initData.randomSeeds
  local uinBase = 9007199254741001
  local budgets = {maxSteps = 32, maxSeconds = 0.01}
  local cases = {
    {left = 40, right = 1, win = true, frame = 1271, damageLeft = 5055, damageRight = 2377},
    {left = 1, right = 40, win = false, frame = 1270, damageLeft = 2365, damageRight = 5055},
  }

  local function makeTeam(uin, level, left)
    local units = {}
    for index, id in ipairs(arena.card_list) do
      local pos = arena.card_site[index]
      if left then pos = (18 - pos // 100) * 100 + pos % 100 end
      units[index] = {uid = uin * 10 + index, uin = uin, id = id, pos = pos, level = level,
        quality = 0, grade = 0, fashionId = config.BaseCard[id].fashion_id, skillLevels = {},
        badgeSuitIds = {}, badgeAttributes = {}}
    end
    return {uin = uin, unitList = units, burstId = 1001, leaderCardId = arena.card_list[1],
      burstOrderSetting = {}, allSealIds = {}, sealBigAttrs = {}, attrItemIds = {}}
  end

  local function init(index)
    local case = cases[index]
    return {seqId = uinBase + index - 1, sceneType = 5, stageId = 2, mapId = arena.arena_map_id,
      actorLeft = makeTeam(uinBase, case.left, true), actorRight = makeTeam(uinBase + 1, case.right, false),
      neutral = {uin = 0, unitList = {}}, enemyUin = uinBase + 1, randomSeeds = seeds, limitFrame = 5400, simulate = true}
  end

  local watched = {"BattleMgr", "BattleData", "BattleControl", "BattleScene", "TableData", "ProtoEnum",
    "MessageSendToGameServer", "IsBattleServer", "IsBattleTest"}
  local original, cache = {}, {}
  for _, name in ipairs(watched) do original[name] = rawget(_G, name) end
  for name, value in pairs(package.loaded) do cache[name] = value end
  local function unchanged()
    for _, name in ipairs(watched) do assert(rawequal(original[name], rawget(_G, name)), name .. " changed") end
    for name, value in pairs(cache) do assert(rawequal(value, package.loaded[name]), name .. " cache changed") end
    for name in pairs(package.loaded) do assert(cache[name] ~= nil, name .. " cache added") end
  end

  local function verify(state, index)
    local complete, codec = state.result.battleData, assert(options.codec)
    local case, sequence = cases[index], uinBase + index - 1
    assert(state.result.win == case.win and complete.totalFrame == case.frame, "native arena win/frame mismatch")
    assert(#complete.teamState1.cardStates == 4 and #complete.teamState2.cardStates == 4 and #complete.unitRecords == 8
      and #complete.skillInfos == 4, "native arena team/record mismatch")
    local damage = {[1] = 0, [2] = 0}
    for _, unit in ipairs(complete.unitDamage) do damage[unit.camp] = damage[unit.camp] + unit.damage end
    assert(damage[1] == case.damageLeft and damage[2] == case.damageRight, "native arena damage mismatch")
    local wire = assert(codec.encode("BattleCompleteData", complete))
    local decoded = assert(codec.decode("BattleCompleteData", wire))
    assert(decoded.initData.seqId == sequence and math.type(decoded.initData.seqId) == "integer", "codec seqId mismatch")
    assert(decoded.initData.actorLeft.uin == uinBase and decoded.initData.actorLeft.unitList[1].uid == uinBase * 10 + 1,
      "codec UIN/UID mismatch")
    assert(decoded.unitRecords[1].uid == complete.unitRecords[1].uid, "codec record UID mismatch")
    return {win = state.result.win, frames = complete.totalFrame, damageLeft = damage[1], damageRight = damage[2],
      stats = state.stats, wireBytes = #wire, codec = true}, wire
  end

  local index, current, reports = 1, solver.start(init(1)), {}
  local completed, encoded = {}, {}
  local runner, terminal = {}, nil
  function runner.step()
    if terminal then return terminal end
    local state = current.step(budgets)
    unchanged()
    if state.status == "pending" then return {status = "pending", case = index, stats = state.stats} end
    if state.status == "complete" then
      reports[index], encoded[index] = verify(state, index)
      completed[index] = state.result
      if index < #cases then
        index = index + 1
        current = solver.start(init(index))
        return {status = "pending", case = index}
      end
    end
    terminal = {status = state.status, error = state.error, reports = reports, stats = state.stats, liveGlobalsUnchanged = true}
    return terminal
  end
  function runner.cancel(reason)
    if not terminal then
      local state = current.cancel(reason)
      unchanged()
      terminal = {status = state.status, error = state.error, reports = reports, liveGlobalsUnchanged = true}
    end
    return terminal
  end
  function runner.result(caseIndex)
    return completed[caseIndex], encoded[caseIndex]
  end
  return runner
end
