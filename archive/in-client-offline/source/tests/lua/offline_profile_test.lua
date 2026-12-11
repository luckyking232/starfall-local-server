local root = arg[1]
package.path = root .. "/patches/lua/?.lua;" .. package.path

local files = {}
local directories = {}
local fileReads = 0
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
          fileReads = fileReads + 1
          if files[path] == nil then error("missing file") end
          return files[path]
        end,
        WriteAllText = function(path, text) files[path] = text end,
        Move = function(source, target)
          if files[target] ~= nil then error("target exists") end
          files[target] = files[source]
          files[source] = nil
        end,
        Replace = function(source, target, backup)
          if files[source] == nil or files[target] == nil then error("replace missing") end
          files[backup] = files[target]
          files[target] = files[source]
          files[source] = nil
        end,
        Copy = function(source, target, overwrite)
          if files[target] ~= nil and not overwrite then error("target exists") end
          files[target] = files[source]
        end,
        Delete = function(path) files[path] = nil end,
      },
    },
  },
}
CS.System.IO.File.Move = nil
CS.System.IO.File.Replace = nil
Application = {persistentDataPath = "/mem"}

local jsonDecodes = 0
local storageJson = require("OfflineJson")
local decodeStorage = storageJson.decode
storageJson.decode = function(text)
  jsonDecodes = jsonDecodes + 1
  return decodeStorage(text)
end
local profileModule = require("OfflineProfile")

local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

local function assertFileWork(reads, decodes, message, action)
  local readsBefore, decodesBefore = fileReads, jsonDecodes
  action()
  assertEqual(fileReads - readsBefore, reads, message .. " reads")
  assertEqual(jsonDecodes - decodesBefore, decodes, message .. " decodes")
end

local function testVerifiedPrimary()
  local slot = "verified-primary"
  local primary = "/mem/StarfallOffline/" .. slot .. "/profile.json"
  local backup = primary .. ".bak"
  local writer = profileModule.new_store(slot)
  local profile = {actor = {uin = 10001, name = "AAA"}}
  writer.save(profile)
  for level = 2, 3 do
    local previous = files[primary]
    profile.actor.level = level
    assertFileWork(1, 0, "warm save validates identical primary by text", function()
      assertEqual(writer.save(profile), level, "warm revision increases")
    end)
    assertEqual(files[backup], previous, "warm save rotates exact primary bytes")
  end

  local reader = profileModule.new_store(slot)
  assertFileWork(1, 1, "cold store independently decodes primary", reader.load)
  assertFileWork(1, 0, "cold load establishes trust for subsequent save", function()
    reader.save(profile)
  end)
  local external = files[primary]
  assertFileWork(1, 1, "another store's newer primary is validated", function()
    writer.save(profile)
  end)
  assertEqual(files[backup], external, "the latest valid external primary is backed up")

  external = files[primary]:gsub('"name":"AAA"', '"name":"BBB"')
  assert(external ~= files[primary] and #external == #files[primary], "fixture changes only content")
  files[primary] = external
  assertFileWork(0, 0, "warm load retains its existing snapshot", function()
    assertEqual(writer.load().actor.name, "AAA", "warm load retains existing actor")
  end)
  assertFileWork(1, 1, "same-length external replacement must be validated", function()
    writer.save(profile)
  end)
  assertEqual(files[backup], external, "validated same-length replacement rotates into backup")

  local corrupt = files[primary]:gsub('"schema_version":1', '"schema_version":2')
  assert(corrupt ~= files[primary] and #corrupt == #files[primary], "fixture preserves length")
  for _, invalid in ipairs({corrupt, ""}) do
    files[primary] = invalid
    assertFileWork(1, 1, "an invalid replacement must be validated", function()
      writer.save(profile)
    end)
    assertEqual(files[backup], external, "invalid replacement preserves valid backup")
  end
  files[primary] = nil
  assertFileWork(0, 0, "missing primary has nothing to validate", function()
    writer.save(profile)
  end)
  assertEqual(files[backup], external, "missing primary preserves valid backup")

  assertFileWork(1, 1, "explicit backup load validates only the backup", writer.load_backup)
  files[primary] = external
  assertFileWork(1, 1, "explicit backup load does not establish primary trust", function()
    writer.save(profile)
  end)

  files[primary] = "corrupt"
  local recovered = profileModule.new_store(slot)
  assertFileWork(2, 2, "cold recovery reads primary and backup", function()
    assertEqual(recovered.load().actor.name, "BBB", "backup recovered")
  end)
  files[primary] = external
  assertFileWork(1, 1, "recovered backup text is validated once it becomes the primary", function()
    recovered.save(profile)
  end)

  local otherSlot = "verified-import"
  local otherPrimary = "/mem/StarfallOffline/" .. otherSlot .. "/profile.json"
  local imported = profileModule.new_store(otherSlot)
  local previous = files[primary]
  files[otherPrimary] = previous
  assertFileWork(1, 2, "cold import validates its input and its own existing primary", function()
    assert(imported.import_text(external))
  end)
  assertEqual(files[otherPrimary .. ".bak"], previous, "import preserves its own previous primary")
  assertEqual(imported.load().actor.name, "BBB", "import commits the requested actor")
  assertFileWork(1, 0, "successful import establishes trust in the written text", function()
    imported.save(profile)
  end)
  local validImport = files[otherPrimary]
  assertFileWork(0, 1, "invalid import checks only its input", function()
    assertEqual(imported.import_text("not-json"), false, "invalid import rejected")
  end)
  assertEqual(files[otherPrimary], validImport, "invalid import leaves primary bytes intact")
  assertFileWork(0, 0, "invalid import preserves the existing warm profile", imported.load)
  assertFileWork(1, 1, "save after failed import verifies primary again", function()
    imported.save(profile)
  end)

  for _, invalid in ipairs({{}, {actor = {uin = 10001}, unsupported = function() end}}) do
    local before = files[otherPrimary]
    assertFileWork(0, 0, "invalid save fails before writing", function()
      assertEqual(pcall(imported.save, invalid), false, "invalid save rejected")
    end)
    assertEqual(files[otherPrimary], before, "invalid save leaves primary bytes intact")
    assertFileWork(0, 0, "invalid save preserves the existing warm profile", imported.load)
    assertFileWork(1, 1, "save after failed validation or encoding verifies primary again", function()
      imported.save(profile)
    end)
  end
end

local function testUnrecoverableEncodedPrimary()
  local slot = "unrecoverable-encoding"
  local primary = "/mem/StarfallOffline/" .. slot .. "/profile.json"
  local store = profileModule.new_store(slot)
  local valid = {actor = {uin = 10001, exp = 100}}
  for _, invalid in ipairs({math.huge, -math.huge, 0 / 0, "control\1character"}) do
    store.save(valid)
    local goodPrimary = files[primary]
    store.save({actor = {uin = 10001, exp = invalid}})
    assertEqual(files[primary .. ".bak"], goodPrimary, "valid backup before unreadable primary")
    local restarted = profileModule.new_store(slot)
    assertEqual(restarted.load().actor.exp, 100, "restart cannot accept the unreadable primary")
    assertFileWork(1, 1, "a successful write alone does not verify unreadable output", function()
      store.save(valid)
    end)
    assertEqual(files[primary .. ".bak"], goodPrimary, "unreadable encoder output must not rotate over a valid backup")
  end
end

local function testDecimalCommaPrimary()
  local originalLocale = assert(os.setlocale(nil, "numeric"))
  local ok, err = pcall(function()
    assert(os.setlocale("French_France.1252", "numeric"), "French numeric locale is required for this fixture")
    assertEqual(tostring(1.5), "1,5", "fixture uses decimal-comma encoding")
    local slot = "decimal-comma-primary"
    local primary = "/mem/StarfallOffline/" .. slot .. "/profile.json"
    local store = profileModule.new_store(slot)
    local valid = {actor = {uin = 10001, exp = 100}}
    store.save(valid)
    local goodPrimary = files[primary]
    assertEqual(store.save({actor = {uin = 10001, ratio = 1.5}}), 2, "original writer accepts decimal output")
    assert(files[primary]:find('"ratio":1,5', 1, true), "original encoder writes comma in numeric literal")
    local restarted = profileModule.new_store(slot)
    assertEqual(restarted.load().actor.exp, 100, "restart recovers the valid backup")
    assertEqual(restarted.revision(), 1, "restart does not load the malformed primary")
    store.save(valid)
    assertEqual(files[primary .. ".bak"], goodPrimary, "decimal comma must not replace the last valid backup")
  end)
  assert(os.setlocale(originalLocale, "numeric"))
  assert(ok, err)
end

local function testSaveIsolation()
  local slot = "save-isolation"
  local primary = "/mem/StarfallOffline/" .. slot .. "/profile.json"
  local store = profileModule.new_store(slot)
  local uid = 800000000000000009
  local input = {actor = {uin = uid}, items = {[uid] = {count = 300}}}
  store.save(input)
  local committed = files[primary]
  input.actor.uin = 0
  input.items[uid].count = 0
  local loaded = store.load()
  assertEqual(loaded.actor.uin, uid, "save keeps its own 64-bit actor")
  assertEqual(loaded.items[uid].count, 300, "save keeps its own sparse numeric map")
  loaded.items[uid].count = 1
  assertEqual(store.load().items[uid].count, 300, "returned load cannot edit the warm cache")
  assertEqual(files[primary], committed, "input and load mutations cannot change committed bytes")

  local draft, result
  local applied, receipt = store.settle_once("isolation", function(profile)
    draft = profile
    profile.items[uid].count = 200
    result = profile.items[uid]
    return result
  end)
  assertEqual(applied, true, "transaction commits")
  committed = files[primary]
  draft.items[uid].count = 0
  receipt.count = 3
  result.count = 4
  local repeated, first = store.settle_once("isolation", function() error("already committed") end)
  assertEqual(repeated, false, "repeat transaction skips mutation")
  assertEqual(first.count, 200, "first result is isolated from the draft and returned receipt")
  first.count = 5
  assertEqual(store.load().processed_transactions.isolation.result.count, 200, "repeat receipt is isolated")
  assertEqual(store.load().items[uid].count, 200, "retained draft cannot edit the warm cache")
  assertEqual(files[primary], committed, "draft and receipt mutations cannot change committed bytes")
  local restarted = profileModule.new_store(slot)
  assertEqual(restarted.load().items[uid].count, 200, "restart preserves committed sparse 64-bit entry")
  local other = profileModule.new_store("receipt-isolation")
  other.save({actor = {uin = uid}})
  assertEqual(other.settle_once("isolation", function() end), true, "same transaction key is independent across slots")
end

local function testWriteFailures()
  local io = CS.System.IO
  local directory, file = io.Directory, io.File
  local failurePoints = {
    {"directory", directory, "CreateDirectory"},
    {"temporary", file, "WriteAllText"},
    {"read", file, "ReadAllText"},
    {"backup", file, "Copy", ".bak"},
    {"primary", file, "Copy", ""},
  }
  for _, point in ipairs(failurePoints) do
    local label, api, operation, copySuffix = table.unpack(point)
    local slot = "failure-" .. label
    local primary = "/mem/StarfallOffline/" .. slot .. "/profile.json"
    local store = profileModule.new_store(slot)
    store.save({actor = {uin = 10001, level = 1}})
    store.save({actor = {uin = 10001, level = 2}})
    local previous, previousBackup = files[primary], files[primary .. ".bak"]
    local apiOriginal = api[operation]
    api[operation] = function(source, target, overwrite)
      if operation == "Copy" and target ~= primary .. copySuffix then
        return apiOriginal(source, target, overwrite)
      end
      if label == "temporary" then
        files[primary .. ".tmp"] = "partial"
      elseif label == "primary" then
        files[primary] = "partial"
      end
      error("injected " .. label)
    end
    local nextProfile = {actor = {uin = 10001, level = 3}}
    local ok, err = pcall(store.save, nextProfile)
    api[operation] = apiOriginal
    assertEqual(ok, false, label .. " failure is reported")
    assert(err:find("injected " .. label, 1, true), "original write error propagates")
    assertEqual(files[primary .. ".tmp"], nil, label .. " failure cleans the temporary file")
    assertEqual(files[primary .. ".bak"], label == "primary" and previous or previousBackup,
      label .. " failure preserves valid backup")
    local restart = profileModule.new_store(slot)
    assertEqual(restart.load().actor.level, 2, label .. " failure is recoverable after restart")
    assertEqual(restart.revision(), 2, label .. " failure retains the last committed revision")
    local readsAfterFailure = label == "primary" and 2 or 1
    assertFileWork(readsAfterFailure, readsAfterFailure, label .. " failure invalidates warm load", function()
      assertEqual(store.load().actor.level, restart.load().actor.level, label .. " warm store recovers same data")
      assertEqual(store.revision(), restart.revision(), label .. " recovery agrees on revision")
    end)
    assertEqual(store.save(nextProfile), 3, label .. " retry commits the next revision")
    assertEqual(files[primary .. ".bak"], previous, label .. " retry retains the previous committed file")
    assertEqual(profileModule.new_store(slot).load().actor.level, 3, label .. " retry survives restart")
  end
end

local store = profileModule.new_store("slot-1")
local original = {
  actor = {uin = 10001, name = "单机玩家"},
  items = {},
  cardList = {},
  processed_battles = {},
}
store.save(original)
local loaded = store.load()
assertEqual(loaded.actor.uin, 10001, "saved actor")
assertEqual(fileReads, 0, "cached profile avoids reparse")
assertEqual(store.revision(), 1, "first revision")

loaded.actor.level = 2
store.save(loaded)
assertEqual(store.revision(), 2, "second revision")
assertEqual(store.load_backup().actor.level, nil, "backup contains original")

local readsBeforeRestart = fileReads
local restarted = profileModule.new_store("slot-1")
restarted.load()
assertEqual(fileReads, readsBeforeRestart + 1, "restart reads profile once")
restarted.load()
assertEqual(fileReads, readsBeforeRestart + 1, "restart reuses cache")

files["/mem/StarfallOffline/slot-1/profile.json"] = "corrupt"
local recoveredStore = profileModule.new_store("slot-1")
local recovered = recoveredStore.load()
assertEqual(recovered.actor.uin, 10001, "recover backup")
assertEqual(recoveredStore.revision(), 1, "backup revision")

store.save(recovered)
local before = store.load()
local beforeRevision = store.revision()
local ok, err = store.import_text("not-json")
assertEqual(ok, false, "invalid import rejected")
assertEqual(type(err), "string", "import error returned")
assertEqual(store.load().actor.uin, before.actor.uin, "invalid import preserves actor")
assertEqual(store.revision(), beforeRevision, "invalid import preserves revision")

local calls = 0
local first = store.settle_battle("battle-1", function(profile)
  calls = calls + 1
  profile.actor.exp = (profile.actor.exp or 0) + 100
end)
local second = store.settle_battle("battle-1", function(profile)
  calls = calls + 1
  profile.actor.exp = (profile.actor.exp or 0) + 100
end)
assertEqual(first, true, "first settlement applied")
assertEqual(second, false, "duplicate settlement skipped")
assertEqual(calls, 1, "reward called once")
assertEqual(store.load().actor.exp, 100, "reward persisted")

local purchaseCalls = 0
local purchased, purchaseResult = store.settle_once("shop:test-order-1", function(profile)
  purchaseCalls = purchaseCalls + 1
  profile.items[1] = {itemId = 21000001, count = 200}
  return {accepted = true, count = 200}
end)
assertEqual(purchased, true, "generic transaction applied")
assertEqual(purchaseResult.accepted, true, "generic transaction returns result")
local repeatedPurchase, repeatedResult = store.settle_once("shop:test-order-1", function()
  purchaseCalls = purchaseCalls + 1
end)
assertEqual(repeatedPurchase, false, "generic transaction replay skipped")
assertEqual(repeatedResult.count, 200, "replay returns original result")
assertEqual(purchaseCalls, 1, "generic mutator called once")
assertEqual(store.load().items[1].count, 200, "generic transaction persisted")
assertEqual(store.load().processed_transactions["shop:test-order-1"].result.accepted, true, "transaction receipt persisted")

local failed, failure = pcall(function()
  store.settle_once("shop:failed", function(profile)
    profile.actor.exp = 999
    error("injected rollback")
  end)
end)
assertEqual(failed, false, "transaction error propagated")
assertEqual(type(failure), "string", "transaction error retained")
assertEqual(store.load().actor.exp, 100, "failed transaction rolls back rewards")
assertEqual(store.load().processed_transactions["shop:failed"], nil, "failed transaction has no receipt")
local validKey, keyError = pcall(function()
  store.settle_once("", function() end)
end)
assertEqual(validKey, false, "empty transaction key rejected")
assertEqual(type(keyError), "string", "invalid key error retained")
local nestedRevision = store.revision()
local nested, nestedError = pcall(function()
  store.settle_once("outer", function(profile)
    profile.actor.exp = 999
    store.settle_once("inner", function() error("nested mutator ran") end)
  end)
end)
assertEqual(nested, false, "nested transaction rejected")
assertEqual(nestedError:find("事务不能嵌套", 1, true) ~= nil, true, "inner mutator did not run")
assertEqual(store.revision(), nestedRevision, "nested transaction leaves the revision intact")
assertEqual(store.load().actor.exp, 100, "nested transaction rolls back the outer mutation")

local crashStore = profileModule.new_store("slot-1")
crashStore.load()
local crashRevision = crashStore.revision()
local normalCopy = CS.System.IO.File.Copy
local normalDelete = CS.System.IO.File.Delete
local function interruptPrimaryCopy(source, target, overwrite)
  if target == "/mem/StarfallOffline/slot-1/profile.json" then
    files[target] = "partial-write"
    error("injected crash")
  end
  return normalCopy(source, target, overwrite)
end
CS.System.IO.File.Copy = interruptPrimaryCopy
local crashed = pcall(function()
  crashStore.settle_once("shop:crash", function(profile)
    profile.actor.exp = 500
  end)
end)
CS.System.IO.File.Copy = normalCopy
assertEqual(crashed, false, "interrupted write is an error")
assertEqual(crashStore.load().actor.exp, 100, "interrupted write rolls back memory")
assertEqual(crashStore.revision(), crashRevision, "interrupted write preserves the loaded revision")
local recoveredCrash = profileModule.new_store("slot-1")
assertEqual(recoveredCrash.load().actor.exp, 100, "interrupted write recovers previous complete file")
assertEqual(recoveredCrash.revision(), crashRevision, "interrupted write recovers the same revision")
local backupPath = "/mem/StarfallOffline/slot-1/profile.json.bak"
local backupBeforeRetry = files[backupPath]
CS.System.IO.File.Copy = interruptPrimaryCopy
CS.System.IO.File.Delete = function() error("cleanup unavailable") end
local failedRetry, retryError = pcall(function()
  recoveredCrash.settle_once("shop:crash", function(profile)
    profile.actor.exp = 500
  end)
end)
CS.System.IO.File.Copy = normalCopy
CS.System.IO.File.Delete = normalDelete
assertEqual(failedRetry, false, "second interrupted write is an error")
assertEqual(files[backupPath], backupBeforeRetry, "failed retry preserves the last good backup")
assertEqual(retryError:find("injected crash", 1, true) ~= nil, true, "cleanup failure preserves the copy error")
assertEqual(recoveredCrash.revision(), crashRevision, "failed retry preserves the recovered revision in memory")
assertEqual(recoveredCrash.load().processed_transactions["shop:crash"], nil, "failed retry has no in-memory receipt")
recoveredCrash = profileModule.new_store("slot-1")
assertEqual(recoveredCrash.load().actor.exp, 100, "second restart recovers the committed balance")
assertEqual(recoveredCrash.revision(), crashRevision, "second restart recovers the committed revision")
assertEqual(recoveredCrash.load().processed_transactions["shop:crash"], nil, "failed retry has no receipt")
local duplicatePurchase, purchaseReceipt = recoveredCrash.settle_once("shop:test-order-1", function()
  error("the original transaction was already committed")
end)
assertEqual(duplicatePurchase, false, "second restart prevents reapplying an earlier transaction")
assertEqual(purchaseReceipt.count, 200, "second restart recovers the earlier transaction result")
local retried = recoveredCrash.settle_once("shop:crash", function(profile)
  profile.actor.exp = 500
end)
assertEqual(retried, true, "recovered transaction can be retried")
local recoveredReplay = profileModule.new_store("slot-1")
recoveredReplay.load()
local replayed = recoveredReplay.settle_once("shop:crash", function(profile)
  profile.actor.exp = 999
end)
assertEqual(replayed, false, "committed transaction does not replay after restart")
assertEqual(recoveredReplay.load().actor.exp, 500, "recovered transaction result stable")

local legacyStore = profileModule.new_store("legacy-battle")
legacyStore.save({actor = {uin = 10001}, processed_battles = {["battle-1"] = {settled_at = 1}}})
local legacyCalls = 0
local legacyApplied = legacyStore.settle_battle("battle-1", function()
  legacyCalls = legacyCalls + 1
end)
assertEqual(legacyApplied, false, "legacy battle remains idempotent")
assertEqual(legacyCalls, 0, "legacy battle receipt avoids new mutation")

local exported = store.export_text()
local other = profileModule.new_store("slot-2")
local imported, importErr = other.import_text(exported)
assertEqual(imported, true, importErr)
assertEqual(other.load().actor.uin, 10001, "imported actor")
assertEqual(other.load().actor.exp, 100, "imported reward")

-- Import into an unopened slot must also protect its only good copy.
other.save(other.load())
local importPath = "/mem/StarfallOffline/slot-2/profile.json"
files[importPath] = "{}"
local importBackup = files[importPath .. ".bak"]
CS.System.IO.File.Copy = function(source, target, overwrite)
  if target == importPath then error("interrupted import") end
  return normalCopy(source, target, overwrite)
end
local importTarget = profileModule.new_store("slot-2")
local importOk = importTarget.import_text(exported)
local staleSaveOk = pcall(other.save, other.load())
CS.System.IO.File.Copy = normalCopy
assertEqual(importOk, false, "interrupted import reported")
assertEqual(staleSaveOk, false, "interrupted save from a cached store reported")
assertEqual(files[importPath .. ".bak"], importBackup, "unopened slot keeps its valid backup")
local restored = profileModule.new_store("slot-2")
assertEqual(restored.load().actor.exp, 100, "import failure leaves earlier slot data readable")
local previousRevision = restored.revision()
assertEqual(importTarget.revision(), previousRevision, "failed import and restart agree on revision")
assertEqual(other.revision(), previousRevision, "failed save discards a revision no longer on disk")
local directSave = profileModule.new_store("slot-2")
assertEqual(directSave.save(restored.load()), previousRevision + 1, "direct save increments the recovered revision")

-- The primary and receipt are already committed when temporary-file cleanup runs.
CS.System.IO.File.Delete = function() error("cleanup unavailable") end
local applied = directSave.settle_once("cleanup-test", function(profile)
  profile.actor.exp = profile.actor.exp + 1
  return profile.actor.exp
end)
CS.System.IO.File.Delete = normalDelete
assertEqual(applied, true, "cleanup failure preserves commit acknowledgement")
local afterCleanup = profileModule.new_store("slot-2")
assertEqual(afterCleanup.revision(), directSave.revision(), "cleanup failure leaves both stores at the committed revision")
local appliedAgain, receipt = afterCleanup.settle_once("cleanup-test", function() error("already committed") end)
assertEqual(appliedAgain, false, "cleanup failure does not reapply the transaction")
assertEqual(receipt, 101, "restart returns the committed receipt")

testUnrecoverableEncodedPrimary()
testDecimalCommaPrimary()
testSaveIsolation()
testWriteFailures()
testVerifiedPrimary()

print("OFFLINE_PROFILE_LUA_OK")
