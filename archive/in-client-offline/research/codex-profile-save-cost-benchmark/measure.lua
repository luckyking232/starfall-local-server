local game = "./outputs/game-source-134405"
local variant = assert(arg[1])
assert(variant == "before" or variant == "after")
local scratch = "./build/codex-profile-save-cost-benchmark/" .. variant
local input = "./build/codex-resume-20261208/seals-ui-starting-profile.json"
local folder = scratch .. "/StarfallOffline/research"
local primary, backup, temporary = folder .. "/profile.json", folder .. "/profile.json.bak", folder .. "/profile.json.tmp"
package.path = scratch .. "/?.lua;./patches/lua/?.lua;" .. game .. "/?.lua;" .. package.path

local function readFile(path)
  local file <close> = assert(io.open(path, "rb"))
  return assert(file:read("a"))
end

local function writeFile(path, data)
  assert(path == primary or path == backup or path == temporary, "write must stay in the research slot")
  local file <close> = assert(io.open(path, "wb"))
  assert(file:write(data))
end

local function exists(path)
  local file <close> = io.open(path, "rb")
  return file ~= nil
end

local active
local function stat(key, started, bytes)
  if not active then return end
  local value = active[key] or {calls = 0, ms = 0, bytes = 0}
  value.calls = value.calls + 1
  value.ms = value.ms + (os.clock() - started) * 1000
  value.bytes = value.bytes + (bytes or 0)
  active[key] = value
end

local function step(label, callback)
  assert(not active)
  active = {}
  local started = os.clock()
  local result = callback()
  stat("total", started)
  local values = active
  active = nil
  for _, key in ipairs({"total", "read", "decode", "restore", "load_clone", "settle_clone", "save_input_clone",
    "storage_copy", "encode", "write_tmp", "copy_backup", "copy_primary", "save_cache_clone", "receipt_clone",
    "save", "settle"}) do
    local value = values[key]
    if value then
      print(string.format("%s,%s,%d,%.3f,%d", label, key, value.calls, value.ms, value.bytes))
    end
  end
  return result, values
end

Application = {persistentDataPath = scratch}
CS = {System = {IO = {
  Directory = {CreateDirectory = function(path) assert(path == folder and exists(primary)) end},
  File = {
    Exists = exists,
    ReadAllText = function(path)
      local started = os.clock()
      local data = readFile(path)
      stat("read", started, #data)
      return data
    end,
    WriteAllText = function(path, data)
      local started = os.clock()
      assert(path == temporary)
      writeFile(path, data)
      stat("write_tmp", started, #data)
    end,
    Copy = function(source, target, overwrite)
      local started = os.clock()
      assert(overwrite and (source == primary and target == backup or source == temporary and target == primary))
      local data = readFile(source)
      writeFile(target, data)
      stat(target == backup and "copy_backup" or "copy_primary", started, #data)
    end,
    Delete = function(path)
      assert(path == temporary)
      assert(os.remove(path))
    end,
  },
}}}

local gameJson = require("Json")
Json = setmetatable({}, {__index = gameJson})
TableData = require("TableData")
Json.encode = function(value)
  local started = os.clock()
  local result = gameJson.encode(value)
  stat("encode", started, #result)
  return result
end

local decoder = require("OfflineJson")
local decode = decoder.decode
decoder.decode = function(data)
  local started = os.clock()
  local result = decode(data)
  stat("decode", started, #data)
  return result
end

local function findUpvalue(fn, name)
  for index = 1, math.huge do
    local found, value = debug.getupvalue(fn, index)
    assert(found, "missing upvalue " .. name)
    if found == name then return index, value end
  end
end

local function upvalue(fn, name)
  local _, value = findUpvalue(fn, name)
  return value
end

-- Join only the caller's upvalue to the probe, keeping recursive calls unwrapped.
local function probe(fn, name, key)
  local index, original = findUpvalue(fn, name)
  local wrapped = function(...)
    local started = os.clock()
    local result = original(...)
    stat(type(key) == "function" and key(...) or key, started)
    return result
  end
  local function holder() return wrapped end
  debug.upvaluejoin(fn, index, holder, 1)
end

local Profile = require("OfflineProfile")
local store = Profile.new_store("research")
local secondStore = Profile.new_store("research")
local loadEnvelope = upvalue(store.load, "loadCurrentEnvelope")
local readEnvelope = upvalue(loadEnvelope, "readEnvelope")
local decodeEnvelope = upvalue(readEnvelope, "decodeEnvelope")
probe(upvalue(decodeEnvelope, "decode_json"), "storage_restore", "restore")
probe(upvalue(store.save, "encode_storage"), "storage_copy", "storage_copy")
probe(store.load, "clone", "load_clone")
probe(store.save, "clone", function(value)
  return value.schema_version and "save_cache_clone" or "save_input_clone"
end)
probe(store.settle_once, "clone", function(value)
  return type(value) == "table" and value.actor and "settle_clone" or "receipt_clone"
end)
local save = store.save
store.save = function(profile)
  local started = os.clock()
  local result = save(profile)
  stat("save", started)
  return result
end
local settle = store.settle_once
store.settle_once = function(key, mutator)
  local started = os.clock()
  local applied, result = settle(key, mutator)
  stat("settle", started)
  return applied, result
end

local source = readFile(input)
writeFile(primary, source)
print("runtime," .. _VERSION .. "," .. #source)
print("phase,metric,calls,ms,bytes")
local profile, coldLoad = step("cold-load", store.load)
local _, warmLoad = step("warm-load", store.load)
local revision, warmRevision = step("warm-revision", store.revision)
local otherRevision, coldRevision = step("cold-revision", secondStore.revision)
assert(revision == otherRevision)
assert(coldLoad.decode.calls == 1 and coldLoad.restore.calls == 1 and coldLoad.load_clone.calls == 1)
assert(not warmLoad.decode and not warmLoad.read and warmLoad.load_clone.calls == 1)
assert(not warmRevision.decode and not warmRevision.read and not warmRevision.load_clone)
assert(coldRevision.decode.calls == 1 and coldRevision.restore.calls == 1 and not coldRevision.load_clone)

local function available(id)
  local total = 0
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == id and (not item.expireStamp or item.expireStamp == 0 or item.expireStamp > os.time())
        and (not item.uin or tonumber(item.uin) == 0 or tonumber(item.uin) == tonumber(profile.actor.uin)) then
      total = total + item.count
    end
  end
  return total
end

local request
for _, row in ipairs(profile.wearInfos or {}) do
  for _, job in pairs(TableData.GetTable("BaseSealJob")) do
    if row.job == job.job and row.bigSealLevel and row.bigSealLevel > 0 then
      local base = job.seal_big_id * 1000
      local level = TableData.GetConfig(base + row.bigSealLevel, "BaseSealBigLevelUp", true)
      local quality = TableData.GetConfig(base + row.bigSealQuality, "BaseSealBigQualityUp", true)
      local affordable = level and quality and row.bigSealLevel < quality.level_max
      if affordable then
        for _, cost in ipairs(level.cost or {}) do
          local id, count = cost:match("^1:(%d+):(%d+)$")
          affordable = affordable and id ~= nil and available(tonumber(id)) >= tonumber(count)
        end
      end
      if affordable then
        request = {job = row.job, toLevel = row.bigSealLevel + 1}
        break
      end
    end
  end
  if request then break end
end
assert(request, "no valid affordable level-up in the research copy")

local name = "SealBigLevelupReq"
local session = (profile.transactionSession or 0) + 1
local head = {sequence = 1}
local seals = require("OfflineSeals").new(store, session)
local progress = require("OfflineProgress").new(store, {record_event = function() error("unexpected progress event") end})
local response, handlerStats = step("growth-handler", function()
  return seals.handlers[name](request, head)
end)
assert(handlerStats.read.calls == 1)
if variant == "before" then
  assert(handlerStats.decode.calls == 1 and handlerStats.restore.calls == 1)
  assert(handlerStats.save_cache_clone.calls == 1)
else
  assert(not handlerStats.decode and not handlerStats.restore and not handlerStats.save_cache_clone)
end
assert(handlerStats.load_clone.calls == 1 and handlerStats.settle_clone.calls == 1)
assert(handlerStats.save_input_clone.calls == 1)
assert(handlerStats.storage_copy.calls == 1 and handlerStats.encode.calls == 1 and handlerStats.receipt_clone.calls == 2)
assert(handlerStats.copy_backup.calls == 1 and handlerStats.copy_primary.calls == 1)
local _, progressStats = step("progress-record", function()
  assert(progress.record(name, request, response, head) == false)
end)
assert(not progressStats.read and not progressStats.decode and not progressStats.load_clone)
local _, syncStats = step("inventory-store", function()
  assert(store.revision() == revision + 1)
  local items = store.load().items
  assert(type(items) == "table")
end)
assert(not syncStats.read and not syncStats.decode and syncStats.load_clone.calls == 1)
local reader = assert(seals.delivery_reader(name, response))
local delivered, deliveryStats = step("seal-delivery-reader", reader)
assert(not deliveryStats.read and not deliveryStats.decode and deliveryStats.load_clone.calls == 1)
print(string.format("sum-of-step-timers,%.3f", handlerStats.total.ms + progressStats.total.ms
  + syncStats.total.ms + deliveryStats.total.ms))
assert(delivered.info.bigSealLevel == request.toLevel)
assert(response.info.bigSealLevel == request.toLevel)
assert(source == readFile(input) and source == readFile(backup) and not exists(temporary))
assert(#readFile(primary) == handlerStats.write_tmp.bytes)
local restarted = Profile.new_store("research")
assert(restarted.revision() == revision + 1)
local replay = require("OfflineSeals").new(restarted, session).handlers[name](request, head)
assert(replay.info.bigSealLevel == request.toLevel and restarted.revision() == revision + 1)
print("verified,one-level,one-revision,backup-byte-identical,source-byte-identical")
