local root, case, directory = arg[1], arg[2], arg[3]
local source = root .. "/outputs/game-source-134405/"
package.path = root .. "/patches/lua/?.lua;" .. source .. "?.lua;" .. package.path

Json = dofile(source .. "Json.lua")
TableData = require("TableData")
Application = {persistentDataPath = "/mem"}
local disk = dofile(root .. "/tests/lua/offline_badge_evidence_boundary_test.lua").disk_io(directory)
CS = {System = {IO = disk}}
CardData = {CalculatorCardAttr = function() return {} end}

local Profile = require("OfflineProfile")
local Gacha = require("OfflineGacha")
local now = 1700000000
local slot, session, sequence = "gacha-boundary", 17, 44
local key = "gacha:DoGachaReq:" .. session .. ":" .. sequence
local resident, limited, collector, starter = 24000002, 24000092, 24000078, 24000001
local uid = 9007199254741093
local cardId, fashionId = 10000224, 12000224

local function eq(actual, expected, label)
  assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end

local function same(actual, expected, label)
  if type(expected) ~= "table" then
    eq(actual, expected, label)
    return
  end
  eq(type(actual), "table", label)
  for name, value in pairs(expected) do same(actual[name], value, label .. "." .. tostring(name)) end
  for name in pairs(actual) do assert(expected[name] ~= nil, label .. " unexpected key " .. tostring(name)) end
end

local function countKeys(t)
  local count = 0
  for _ in pairs(t) do count = count + 1 end
  return count
end

local newDraws = {
  ["resident-single"] = {resident, 24001021, 1},
  ["resident-ten"] = {resident, 24001022, 10},
  ["starter-ten"] = {starter, 24001012, 10},
  ["limited-single"] = {limited, 24001921, 1},
  ["limited-ten"] = {limited, 24001922, 10},
  ["collector-guarantee"] = {collector, 24001781, 1},
  free = {resident, 24001021, 1},
  supplement = {resident, 24001022, 10},
  ["missing-model"] = {resident, 24001021, 1},
}
local draw = newDraws[case]
if draw then
  local pool = assert(TableData.GetConfig(draw[1], "BaseGacha"))
  eq(pool.gacha_mode[draw[3] == 1 and 1 or #pool.gacha_mode], draw[2], "original mode")
  eq(TableData.GetConfig(draw[2], "BaseGachaMode").gacha_time, draw[3], "original draw count")
end

local item = {tupleType = 2, itemId = cardId, count = 1, uid = uid}
local recorded = {
  {poolId = limited, gachaDrop = {item}, timestamp = now - 600, uin = 10001, index = 4, recordId = 16},
  {poolId = 24000093, gachaDrop = {item}, timestamp = now - 300, uin = 10001, index = 5, recordId = 18},
}
local poolShow = {poolId = limited, exchangeList = {}, floorCount = 29, floorMax = 70, isReach = true}
local oldResult = {
  drops = {{item = item, changeItem = {}, isNew = true}}, poolInfo = {poolShow}, poolId = limited,
  openList = {[tostring(limited)] = -1}, dailyGachaCount = {["24001921"] = 2},
  totalGachaCount = {["24001921"] = 29}, dailyFreeCount = {["24001921"] = 1},
}
local profile = {
  actor = {uin = 10001, level = 1}, transactionSession = session,
  items = {
    {itemUid = uid - 2, itemId = 21100001, count = case == "free" and 0 or case == "supplement" and 3 or 20, uin = 10001},
    {itemUid = uid - 1, itemId = 21100004, count = 20, uin = 10001},
    {itemUid = uid + 1, itemId = 21000001, count = 10000, uin = 10001},
  },
  cardList = {{cardUid = uid, cardId = cardId, fashionId = fashionId, ownFashionIds = {[fashionId] = now - 600}}},
  ownFashions = {[fashionId] = now - 600}, cardsDirty = true, fashionDirty = true,
  gachaInfo = {
    openList = {[resident] = -1, [starter] = -1, [limited] = -1, [collector] = -1},
    poolList = {poolShow, {poolId = collector, floorCount = 69, floorMax = 70, isReach = true}},
    dailyGachaCount = {[24001021] = 2}, totalGachaCount = {[24001021] = 13},
    dailyFreeCount = {[24001021] = case == "free" and 1 or 0},
  },
  gachaDirty = true,
  gachaState = {
    localSimulation = true, rngSeed = 1234567, rngCounter = 31, floorsSeeded = true,
    floors = {[21] = 69, [22] = 9}, targetCount = {[2] = 1}, dailyDay = "2023-11-13",
    records = {["1"] = recorded}, recordIndex = {["1"] = 5}, recordSeq = 18,
    historyPools = {[24000093] = true},
  },
  processed_transactions = {["unrelated:receipt"] = {result = {amount = 13}, settled_at = now - 10}},
}
if case == "free" then profile.gachaState.dailyDay = require("OfflineTime").day_key(now) end
if case == "legacy-replay" then
  profile.gachaInfo.openList[limited] = now - 1
  profile.processed_transactions[key] = {result = oldResult, settled_at = now - 600}
end

local store = Profile.new_store(slot)
store.save(profile)
store.save(profile)
local primary = "/mem/StarfallOffline/" .. slot .. "/profile.json"
local before, backup, revision = disk.File.ReadAllText(primary), disk.File.ReadAllText(primary .. ".bak"), store.revision()
local transactions = countKeys(store.load().processed_transactions)
local writes, rngCalls, clockCalls, modelReads = 0, 0, 0, 0
local write = disk.File.WriteAllText
disk.File.WriteAllText = function(...)
  writes = writes + 1
  return write(...)
end
local gacha = Gacha.new(store, session, function()
  rngCalls = rngCalls + 1
  return 1
end, function()
  clockCalls = clockCalls + 1
  return now
end)
local getConfig, getTable = TableData.GetConfig, TableData.GetTable
local legacyPoolDisplay = {type = getConfig(limited, "BaseGacha").type}
TableData.GetConfig = function(id, name, ...)
  if case == "legacy-replay" and id == limited and name == "BaseGacha" then
    -- The original display row is readable even though the generator cannot build the drop model.
    return legacyPoolDisplay
  end
  if name == "BaseGacha" or name == "BaseGachaBottomPool" or name == "BaseGachaBottomUp" then
    modelReads = modelReads + 1
    if case == "missing-model" or case == "legacy-replay" then error("fixture pool model is unavailable") end
  end
  return getConfig(id, name, ...)
end
TableData.GetTable = function(name)
  if name == "BaseGacha" then modelReads = modelReads + 1 end
  return getTable(name)
end

local function unchanged()
  local cold = Profile.new_store(slot)
  local after = cold.load()
  assert(disk.File.ReadAllText(primary) == before and disk.File.ReadAllText(primary .. ".bak") == backup,
    ("primary/backup bytes changed; revision %d -> %d, RNG calls %d, stored RNG %d, receipts %d -> %d"):format(
      revision, cold.revision(), rngCalls, after.gachaState.rngCounter, transactions,
      countKeys(after.processed_transactions)))
  eq(cold.revision(), revision, "cold revision")
  eq(store.revision(), revision, "active revision")
  eq(countKeys(after.processed_transactions), transactions, "transaction receipt count")
  eq(after.gachaState.rngCounter, 31, "stored RNG counter")
  eq(writes, 0, "disk writes")
  eq(rngCalls, 0, "RNG calls")
  eq(clockCalls, 0, "gacha clock calls")
  eq(modelReads, 0, "pool model reads")
end

local function deferred(result)
  assert(type(result) == "table" and type(result._offlineDisabledReason) == "string", "expected evidence deferral")
  assert(result._offlineDisabledReason:find("分配", 1, true) and result._offlineDisabledReason:find("待核对", 1, true))
  eq(countKeys(result), 1, "no success result")
end

if draw then
  local ok, result = pcall(gacha.handlers.DoGachaReq, {gachaMode = draw[2]}, {sequence = sequence})
  unchanged()
  assert(ok, result)
  deferred(result)
elseif case == "validation" then
  for _, request in ipairs({false, {}, {gachaMode = "24001021"}, {gachaMode = 24001021.5}, {gachaMode = 99999999}}) do
    local ok, result = pcall(gacha.handlers.DoGachaReq, request, {sequence = sequence})
    assert(not ok and type(result) == "string", "invalid new mode must be explicitly rejected")
  end
  for _, head in ipairs({false, {}, {sequence = ""}}) do
    local ok, result = pcall(gacha.handlers.DoGachaReq, {gachaMode = 24001021}, head)
    assert(not ok and type(result) == "string", "invalid transaction key must be explicitly rejected")
  end
  for _, request in ipairs({false, {}, {poolId = "1"}, {poolId = -1}, {poolId = 1.5}}) do
    eq(pcall(gacha.handlers.GetGachaRecordsReq, request), false, "invalid record request")
  end
  unchanged()
elseif case == "legacy-replay" then
  same(gacha.handlers.DoGachaReq({gachaMode = 24001921}, {sequence = sequence}), oldResult, "closed pool receipt")
  local cold = Gacha.new(Profile.new_store(slot), session)
  same(cold.handlers.DoGachaReq({gachaMode = 99999999}, {sequence = sequence}), oldResult, "cold receipt without mode")
  local nextSession = Gacha.new(store, session + 1)
  deferred(nextSession.handlers.DoGachaReq({gachaMode = 24001921}, {sequence = sequence}))
  local alternateStore = Profile.new_store("gacha-other-slot")
  alternateStore.save({actor = {uin = 10002}, items = {}})
  alternateStore.save({actor = {uin = 10002}, items = {}})
  local alternatePath = "/mem/StarfallOffline/gacha-other-slot/profile.json"
  local alternateBefore = disk.File.ReadAllText(alternatePath)
  local alternateBackup = disk.File.ReadAllText(alternatePath .. ".bak")
  local alternate = Gacha.new(alternateStore, session)
  writes = 0
  deferred(alternate.handlers.DoGachaReq({gachaMode = 24001921}, {sequence = sequence}))
  eq(alternateStore.revision(), 2, "distinct slot revision")
  assert(disk.File.ReadAllText(alternatePath) == alternateBefore, "distinct slot primary bytes")
  assert(disk.File.ReadAllText(alternatePath .. ".bak") == alternateBackup, "distinct slot backup bytes")
  unchanged()
elseif case == "records" then
  local response = gacha.handlers.GetGachaRecordsReq({poolId = 1})
  same(response.records, recorded, "legacy order, pool, time and exact UID")
  response.records[1].gachaDrop[1].uid = 0
  same(gacha.handlers.GetGachaRecordsReq({poolId = 1}).records, recorded, "record result copy")
  eq(#gacha.handlers.GetGachaRecordsReq({poolId = limited}).records, 0, "shared record key stays distinct from pool ID")
  eq(#gacha.handlers.GetGachaRecordsReq({poolId = 99999999}).records, 0, "unknown record key stays empty")
  unchanged()
else
  error("unknown gacha test case: " .. tostring(case))
end
print("OFFLINE_GACHA_LUA_OK " .. case)
