local root, game, case = arg[1], arg[2], arg[3]
package.path = game .. "/?.lua;" .. root .. "/patches/lua/?.lua;" .. package.path

Json = require("Json")
TableData = require("TableData")
Proto = require("Proto")
SealData = require("SealData")
local listeners = {}
Net = {AddListener = function(name, handler) listeners[name] = handler end}
require("SealService")

local files = {}
Application = {persistentDataPath = "/memory"}
CS = {System = {IO = {
  Directory = {CreateDirectory = function() end},
  File = {
    Exists = function(path) return files[path] ~= nil end,
    ReadAllText = function(path) return assert(files[path]) end,
    WriteAllText = function(path, data) files[path] = data end,
    Copy = function(source, target) files[target] = assert(files[source]) end,
    Delete = function(path) files[path] = nil end,
  },
}}}

local profileModule = require("OfflineProfile")
local uin = 9007199254741011
local baseUid = 9007199254741090
local store = profileModule.new_store(case)
store.save({actor = {uin = uin}, items = {}, nextItemUid = baseUid})

local ok, sealModule = pcall(require, "OfflineSeals")
assert(ok, "offline seal handlers must be available: " .. tostring(sealModule))
local seals = sealModule.new(store, 1)
local function equal(actual, expected, label)
  assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function call(name, msg, sequence)
  return seals.handlers[name](msg, {sequence = sequence})
end
local function seed(update)
  local profile = store.load()
  update(profile)
  store.save(profile)
end
local function item(uid, id, count, expiry)
  return {itemUid = uid, itemId = id, count = count, uin = uin, expireStamp = expiry or 0}
end
local function stack(uid)
  for _, row in ipairs(store.load().items) do
    if tostring(row.itemUid) == tostring(uid) then return row end
  end
end
local function unchanged(name, msg, sequence, reason)
  local before = store.revision()
  local settle = store.settle_once
  local calls = 0
  store.settle_once = function(...)
    calls = calls + 1
    return settle(...)
  end
  local applied, result = pcall(call, name, msg, sequence)
  store.settle_once = settle
  if reason then
    assert(applied and result._offlineDisabledReason:find(reason, 1, true), name .. " pending reason")
    equal(calls, 0, "pending request must be rejected before starting a transaction")
  else
    equal(applied, false, name .. " must reject invalid input")
  end
  equal(store.revision(), before, name .. " must keep inventory/state/receipts untouched")
  local receipts = store.load().processed_transactions or {}
  equal(receipts["seal:" .. name .. ":1:" .. sequence], nil, name .. " has no rejected receipt")
end

if case == "wear" then
  seed(function(profile)
    profile.wearInfos = {{job = 2, uin = uin, sealIds = {}, bigSealLevel = 7, bigSealQuality = 0,
      archivedField = "retained"}}
    local now = os.time()
    profile.items = {
      item(baseUid + 1, 21171101, 2), item(baseUid + 2, 21171102, 1), item(baseUid + 3, 21171201, 1, now + 3600),
      item(baseUid + 4, 21172101, 3), item(baseUid + 5, 21171301, 1, now - 3600),
      item(baseUid + 6, 21171301, 0),
    }
  end)
  seals.initialize_profile()
  local snapshot = call("GetSealWearInfoReq", {}, 1)
  equal(#snapshot.wearInfos, 4, "one row per configured profession")
  for index, job in ipairs({1, 2, 4, 5}) do
    local row = snapshot.wearInfos[index]
    equal(row.job, job, "profession order")
    equal(row.uin, uin, "int64 account")
    equal(#row.sealIds, 0, "empty archive slots")
    equal(row.bigSealLevel, job == 2 and 7 or 0, "archive growth or observed zero sentinel")
    equal(row.bigSealQuality, 0, "quality")
    equal(row.bigSealAddUpLevel, 0, "missing amplify field defaults to zero")
  end
  equal(store.load().wearInfos[1].archivedField, "retained", "preserve additional archive field")
  local initialized = store.revision()
  seals.initialize_profile()
  equal(store.revision(), initialized, "normalization is idempotent")
  listeners.GetSealWearInfoRsp(snapshot)
  for seq, msg in ipairs({
    {job = 3, sealIds = {21171101}}, {job = 1, sealIds = {21172101}},
    {job = 1, sealIds = {21171101, 21171102}}, {job = 1, sealIds = {21171301}},
    {job = 1, sealIds = {21171103}}, {job = 1, sealIds = {[2] = 21171101}},
    {job = 1, sealIds = false},
  }) do
    unchanged("WearSealReq", msg, seq)
  end
  local worn = call("WearSealReq", {job = 1, sealIds = {21171101, 21171201}}, 8)
  listeners.WearSealRsp(worn)
  equal(SealData.GetAllEquippedSealsInfo()[1].sealIds[2], 21171201, "original wear response listener")
  equal(SealData.GetAllEquippedSealsInfo()[1].bigSealLevel, 0, "small seal does not initialize large seal")
  local replaced = call("WearSealReq", {job = 1, sealIds = {21171102}}, 9)
  equal(#replaced.wearInfo.sealIds, 1, "wear is a complete list replacement")
  equal(replaced.wearInfo.sealIds[1], 21171102, "wear replaces an existing hole")
  equal(stack(baseUid + 1).count, 2, "wear keeps inventory")
  equal(stack(baseUid + 2).count, 1, "replacement keeps inventory")
  equal(store.load().sealWearDirty, true, "archive read must observe new state")
  unchanged("TakeoffSealReq", {job = 1, sealId = 21172101}, 1)
  unchanged("TakeoffSealReq", {job = 1, sealId = false}, 4)
  listeners.WearSealRsp(call("WearSealReq", {job = 1, sealIds = {21171102, 21171201}}, 10))
  listeners.TakeoffSealRsp(call("TakeoffSealReq", {job = 1, sealId = 21171102}, 2))
  equal(SealData.GetAllEquippedSealsInfo()[1].sealIds[1], 21171201, "single removal keeps other holes")
  listeners.TakeoffSealRsp(call("TakeoffSealReq", {job = 1, sealId = 0}, 3))
  equal(#SealData.GetAllEquippedSealsInfo()[1].sealIds, 0, "zero clears all holes")
  local beforeReplay = store.revision()
  equal(#call("WearSealReq", {job = 1, sealIds = {21171102, 21171201}}, 10).wearInfo.sealIds, 2,
    "same sequence returns the saved wear receipt")
  equal(#call("GetSealWearInfoReq", {}, 1).wearInfos[1].sealIds, 0, "replay cannot change the current wear row")
  equal(store.revision(), beforeReplay, "read and replay do not write")
elseif case == "composite" then
  seed(function(profile)
    profile.items = {
      item(baseUid + 1, 21171101, 1, os.time() - 3600), item(tostring(baseUid + 2), 21171101, 1),
      item(baseUid + 3, 21171101, 2), item(baseUid + 4, 21000003, 350), item(baseUid + 5, 21000003, 2650),
      item(baseUid + 6, 21171102, 20, os.time() - 3600), item(baseUid + 7, 21171104, 4),
      item(baseUid + 8, 21000023, 1), item(baseUid + 9, 21000023, 1),
    }
  end)
  seals.initialize_profile()
  unchanged("CompositeSealReq", {sealId = 21171101, count = 3}, 1)
  unchanged("CompositeSealReq", {sealId = 21171110, count = 2}, 2)
  unchanged("CompositeSealReq", {sealId = 21171101, count = 4}, 3)
  unchanged("CompositeSealReq", {sealId = 21171104, count = 4, useLucky = "true"}, 4)
  local result = call("CompositeSealReq", {sealId = 21171101, count = 2}, 5)
  local gain = result.gainItems[1]
  equal(gain.tupleType, 1, "item tuple rather than a nested drop")
  equal(gain.itemId, 21171102, "configured next item")
  equal(gain.count, 1, "two materials yield one item")
  equal(gain.uid, baseUid + 10, "skip existing UIDs without int64 rounding")
  equal(stack(gain.uid).uin, uin, "grant belongs to the correct int64 account")
  equal(stack(gain.uid).count, 1, "award exists in the same inventory")
  equal(stack(baseUid + 1).count, 1, "expired stack is ignored")
  equal(stack(baseUid + 2), nil, "spent exact string int64 stack is removed")
  equal(stack(baseUid + 3).count, 1, "partial numeric int64 stack persists")
  equal(stack(baseUid + 4), nil, "spent coin stack is removed")
  equal(stack(baseUid + 5).count, 2000, "coins span stacks")
  equal(stack(baseUid + 6).count, 20, "expired output stack is not revived")
  equal(store.load().itemsDirty, true, "inventory read bypasses the archive")
  local lucky = call("CompositeSealReq", {sealId = 21171104, count = 4, useLucky = true}, 6).gainItems[1]
  equal(lucky.itemId, 21171105, "guaranteed lucky recipe output")
  equal(lucky.count, 2, "multi-attempt recipe counts material units")
  equal(stack(lucky.uid).count, 2, "batch reward added to inventory")
  for offset = 7, 9 do equal(stack(baseUid + offset), nil, "lucky spend uses both stacks") end
  equal(stack(baseUid + 5), nil, "two remaining coin charges")
  local revision = store.revision()
  store = profileModule.new_store(case)
  seals = sealModule.new(store, 1)
  equal(call("CompositeSealReq", {sealId = 21171104, count = 4, useLucky = true}, 6).gainItems[1].uid,
    lucky.uid, "restarted store reads the saved high-int64 receipt")
  equal(store.revision(), revision, "receipt replay does not settle again")
  seals = sealModule.new(store, 2)
  local restarted = pcall(call, "CompositeSealReq", {sealId = 21171104, count = 4, useLucky = true}, 6)
  equal(restarted, false, "reusing a sequence in a new session checks current inventory")
  local other = profileModule.new_store("other-composite")
  local foreignMaterial = item(1, 21171101, 2)
  local otherGold = item(2, 21000003, 1000)
  otherGold.uin = uin + 1
  other.save({actor = {uin = uin + 1}, items = {foreignMaterial, otherGold}})
  local isolated = sealModule.new(other, 1)
  local otherRevision = other.revision()
  equal(pcall(isolated.handlers.CompositeSealReq, {sealId = 21171101, count = 2}, {sequence = 5}), false,
    "the other slot cannot use the first account's material")
  equal(other.revision(), otherRevision, "foreign material rejection does not settle the transaction")
  local otherProfile = other.load()
  local otherMaterial = item(3, 21171101, 2)
  otherMaterial.uin = tostring(uin + 1)
  table.insert(otherProfile.items, otherMaterial)
  other.save(otherProfile)
  equal(isolated.handlers.CompositeSealReq({sealId = 21171101, count = 2}, {sequence = 5}).gainItems[1].uid,
    100001, "other slot independently settles reused transaction key")
  equal(other.load().items[1].count, 2, "the other slot's successful spend leaves the foreign stack untouched")
  equal(other.load().items[2].uin, uin + 1, "the other slot receives the award under its own int64 account")
  equal(store.revision(), revision, "other slot leaves original profile untouched")
elseif case == "growth" then
  seals.initialize_profile()
  seed(function(profile)
    profile.wearInfos[1].bigSealLevel = 1
    profile.wearInfos[2].bigSealLevel = 15
    profile.wearInfos[3].bigSealLevel = 10
    profile.wearInfos[3].bigSealAddUpLevel = 1
    profile.wearInfos[4].bigSealLevel = 9
    profile.wearInfos[4].bigSealAddUpLevel = 1
    profile.items = {
      item(1, 21000003, 1020), item(2, 21000003, 62000), item(3, 21000501, 1019),
      item(4, 21000512, 10), item(5, 21000521, 50), item(6, 21030501, 2),
      item(7, 21020005, 3), item(8, 21000501, 1, os.time() - 10),
    }
  end)
  unchanged("SealBigLevelupReq", {job = 1, toLevel = 3}, 1)
  unchanged("SealBigLevelupReq", {job = 1, toLevel = 16}, 2)
  unchanged("SealBigQualityUpReq", {job = 1}, 3)
  unchanged("SealBigAddUpReq", {job = 5}, 4)
  seed(function(profile) table.insert(profile.items, item(9, 21000501, 1)) end)
  listeners.SealBigLevelupRsp(call("SealBigLevelupReq", {job = 1, toLevel = 3}, 5))
  equal(SealData.GetAllEquippedSealsInfo()[1].bigSealLevel, 3, "upgrade sends the full current profession row")
  equal(stack(1), nil, "current levels 1 and 2 cost 1020 gold")
  equal(stack(3), nil, "current levels consume 1019 upgrade material")
  equal(stack(8).count, 1, "expired upgrade material persists")
  equal(stack(9), nil, "upgrade cost spans the last material stack")
  listeners.SealBigQualityUpRsp(call("SealBigQualityUpReq", {job = 2}, 6))
  equal(SealData.GetAllEquippedSealsInfo()[2].bigSealLevel, 15, "breakthrough maintains level")
  equal(SealData.GetAllEquippedSealsInfo()[2].bigSealQuality, 1, "breakthrough advances quality")
  equal(stack(2).count, 12000, "current quality gold cost")
  equal(stack(4), nil, "breakthrough consumed configured material")
  equal(stack(5), nil, "breakthrough consumed configured material")
  listeners.SealBigAddUpRsp(call("SealBigAddUpReq", {job = 4}, 7))
  equal(SealData.GetAllEquippedSealsInfo()[4].bigSealAddUpLevel, 2, "configured amplify tier advances")
  equal(stack(2), nil, "current amplify gold cost")
  equal(stack(6), nil, "current amplify configured material")
  equal(stack(7), nil, "current amplify configured material")
  equal(SealData.GetSealBigAttrs()[1] ~= nil, true, "consumer builds original colon-separated DTO")
  seed(function(profile)
    profile.wearInfos[1].bigSealLevel = 270
    profile.wearInfos[1].bigSealQuality = 8
    profile.wearInfos[1].bigSealAddUpLevel = 10
  end)
  unchanged("SealBigLevelupReq", {job = 1, toLevel = 271}, 8)
  unchanged("SealBigQualityUpReq", {job = 1}, 9)
  unchanged("SealBigAddUpReq", {job = 1}, 10)
  seed(function(profile)
    profile.wearInfos[1].bigSealLevel = 10
    profile.wearInfos[1].bigSealQuality = 0
    profile.wearInfos[1].bigSealAddUpLevel = 1001
    profile.items = {item(10, 21000003, 12000), item(11, 21030501, 2), item(12, 21020005, 3)}
  end)
  unchanged("SealBigAddUpReq", {job = 1}, 11)
elseif case == "pending" then
  seals.initialize_profile()
  seed(function(profile)
    profile.wearInfos[2].bigSealLevel = 10
    profile.items = {item(1, 21171104, 2), item(2, 21171101, 3), item(3, 21000003, 2000)}
  end)
  call("WearSealReq", {job = 1, sealIds = {21171101}}, 1)
  unchanged("CompositeSealReq", {sealId = 21171104, count = 2, useLucky = false}, 2, "成功率低于100%")
  local remaining = call("CompositeSealReq", {sealId = 21171101, count = 2}, 3)
  equal(remaining.gainItems[1].count, 1, "a worn material can be used if one eligible copy remains")
  seed(function(profile)
    table.insert(profile.items, item(11, 21171101, 1))
    table.insert(profile.items, item(12, 21171101, 5, os.time() - 3600))
  end)
  unchanged("CompositeSealReq", {sealId = 21171101, count = 2}, 4, "最后一枚已佩戴印章")
  unchanged("SealBigLevelupReq", {job = 4, toLevel = 2}, 5, "首次成长")
  unchanged("SealBigQualityUpReq", {job = 4}, 6, "首次成长")
  unchanged("SealBigAddUpReq", {job = 4}, 7, "首次成长")
  unchanged("SealBigAddUpReq", {job = 2}, 8, "首次增幅")
elseif case == "ownership" then
  local foreign = uin + 1
  seals.initialize_profile()
  seed(function(profile)
    local sourceForeign = item(1, 21171101, 3)
    local coinForeign = item(2, 21000003, 10000)
    local rewardForeign = item(3, 21171102, 4)
    local sourceOwned = item(4, 21171101, 1)
    local rewardOwned = item(5, 21171102, 3)
    local coinLegacy = item(6, 21000003, 1000)
    local foreignWear = item(7, 21171201, 7)
    local zeroLegacy = item(8, 21171301, 1)
    sourceForeign.uin, coinForeign.uin = foreign, tostring(foreign)
    rewardForeign.uin, foreignWear.uin = tostring(foreign), foreign
    sourceOwned.uin, coinLegacy.uin, zeroLegacy.uin = tostring(uin), nil, "0"
    profile.items = {sourceForeign, coinForeign, rewardForeign, sourceOwned, rewardOwned, coinLegacy, foreignWear, zeroLegacy}
  end)
  unchanged("WearSealReq", {job = 1, sealIds = {21171201}}, 1)
  unchanged("CompositeSealReq", {sealId = 21171101, count = 2}, 2)
  equal(call("WearSealReq", {job = 1, sealIds = {21171301}}, 3).wearInfo.sealIds[1], 21171301,
    "legacy owner zero remains usable")
  seed(function(profile)
    local source = item(9, 21171101, 3)
    source.uin = nil
    table.insert(profile.items, source)
  end)
  unchanged("CompositeSealReq", {sealId = 21171101, count = 4}, 4)
  local gain = call("CompositeSealReq", {sealId = 21171101, count = 2}, 5).gainItems[1]
  equal(gain.uid, 5, "reward stacks into the matching account even when a foreign stack comes first")
  equal(stack(1).count, 3, "foreign materials were not consumed")
  equal(stack(2).count, 10000, "foreign coins were not consumed")
  equal(stack(3).count, 4, "foreign reward stack was not changed")
  equal(stack(4), nil, "exact string int64 owner matches the account")
  equal(stack(5).count, 4, "own reward stack was updated")
  equal(stack(6), nil, "legacy missing owner currency was accepted")
  equal(stack(9).count, 2, "legacy missing owner material was accepted")
elseif case == "wear-owner" then
  seed(function(profile)
    profile.wearInfos = {
      {job = 1, uin = tostring(uin + 1), sealIds = {21171101}, bigSealLevel = 15, bigSealQuality = 1,
        bigSealAddUpLevel = 1},
      {job = 2, uin = 0, sealIds = {21172101}, bigSealLevel = 7, bigSealQuality = 0, bigSealAddUpLevel = 0},
    }
    profile.items = {item(4, 21171102, 2)}
  end)
  seals.initialize_profile()
  local rows = call("GetSealWearInfoReq", {}, 1).wearInfos
  equal(rows[1].uin, uin, "foreign profession row does not become the account's row")
  equal(#rows[1].sealIds, 0, "foreign profession contributes no seals")
  equal(rows[1].bigSealLevel, 0, "foreign profession contributes no big seal level")
  equal(rows[2].uin, uin, "default proto owner is completed with the current account")
  equal(rows[2].sealIds[1], 21172101, "legacy profession data is preserved")
  local ids, big = sealModule.battle_fields(store.load())
  equal(table.concat(ids, ","), "21172101", "battle also excludes foreign small seals")
  equal(big[1], "1:0:0:0", "battle also excludes foreign growth")
  equal(call("WearSealReq", {job = 1, sealIds = {21171102}}, 2).wearInfo.sealIds[1], 21171102,
    "a local profession row remains writable")
  equal(store.load().wearInfos[1].sealIds[1], 21171101, "foreign source row was not rewritten")
elseif case == "quality-floor" then
  seals.initialize_profile()
  seed(function(profile)
    profile.wearInfos[1].bigSealLevel = 1
    profile.wearInfos[1].bigSealQuality = 1
    profile.wearInfos[2].bigSealLevel = 12
    profile.wearInfos[2].bigSealQuality = 1
    profile.wearInfos[2].bigSealAddUpLevel = 1
    profile.items = {
      item(1, 21000003, 100000), item(2, 21000501, 1250), item(3, 21030501, 2), item(4, 21020005, 3),
    }
  end)
  unchanged("SealBigLevelupReq", {job = 1, toLevel = 2}, 1)
  unchanged("SealBigQualityUpReq", {job = 1}, 2)
  unchanged("SealBigAddUpReq", {job = 2}, 3)
  seed(function(profile) profile.wearInfos[1].bigSealLevel = 15 end)
  equal(call("SealBigLevelupReq", {job = 1, toLevel = 16}, 4).info.bigSealLevel, 16,
    "the previous breakthrough cap is a valid level for the current quality")
  equal(stack(1).count, 99250, "legal boundary pays the current level row")
end

print("OFFLINE_SEALS_OK " .. case)
