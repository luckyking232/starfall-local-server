local path = CS.UnityEngine.Application.persistentDataPath
local slot = assert(io.open(path .. "/StarfallOffline/profile-slot.txt", "r"))
assert(slot:read("a") == "dispatch-research", "refusing to replay against a non-test profile")
slot:close()
local result = assert(loadfile(path .. "/o.dispatch-production.lua"))()
LeanTween.delayedCall(8, function()
  local ok, err = xpcall(function()
    local store = result.store
    local profile = store.load()
    assert(profile.testFixture and profile.testFixture.localSimulation == true, "missing test fixture marker")
    local key, session, sequence
    for candidate in pairs(profile.processed_transactions or {}) do
      local savedSession, savedSequence = candidate:match("^dispatch:RewardDispatchInfoReq:(%d+):(%d+)$")
      if savedSession then
        assert(not key, "multiple dispatch claim receipts")
        key, session, sequence = candidate, tonumber(savedSession), tonumber(savedSequence)
      end
    end
    assert(key and session and sequence, "missing dispatch claim receipt")
    local before = store.export_text()
    local revision = store.revision()
    local original = profile.processed_transactions[key].result
    local dispatch = require("OfflineDispatch").new(store, session)
    local replay = dispatch.handlers.RewardDispatchInfoReq({groupId = 70073301}, {sequence = sequence})
    local json = require("Json")
    local receiptMatches = original.level == replay.level and original.exp == replay.exp
      and #original.groups == #replay.groups and #original.drops == #replay.drops
    for index, originalDrop in ipairs(original.drops) do
      local replayDrop = replay.drops[index]
      receiptMatches = receiptMatches and originalDrop.isNew == replayDrop.isNew
        and originalDrop.item.tupleType == replayDrop.item.tupleType
        and originalDrop.item.itemId == replayDrop.item.itemId
        and originalDrop.item.count == replayDrop.item.count
        and originalDrop.item.uid == replayDrop.item.uid
    end
    local trigger = result.exploration.handlers.ManorTriggerEventReq({
      eventId = 76201103, coordinate = "-16:20", mapSubId = 7, nodeCoordinate = "",
    })
    assert(trigger.event.eventId == 76201103 and trigger.event.gridId == 75101103, "resident event mismatch")
    local wrongGrid = pcall(result.exploration.handlers.ManorTriggerEventReq,
      {eventId = 76201103, gridId = 75101104, mapSubId = 7})
    local after = store.load()
    local unchanged = before == store.export_text() and revision == store.revision()
    assert(after.dispatch.level == 1 and after.dispatch.exp == 50 and next(after.dispatch.groups) == nil,
      "dispatch progression changed during replay")
    local coinCount = 0
    for _, item in ipairs(after.items) do
      assert(item.itemId ~= 21000022, "dispatch exp became a normal item")
      if item.itemId == 21000025 then coinCount = coinCount + item.count end
    end
    assert(coinCount == 31, "dispatch coin reward changed during replay")
    assert(receiptMatches, "receipt fields differ: " .. json.encode(original) .. " / " .. json.encode(replay))
    assert(unchanged, "profile changed during replay")
    assert(not wrongGrid, "wrong grid was accepted")
    local file = assert(io.open(path .. "/offline_dispatch_replay.txt", "w"))
    file:write("profileUnchanged=" .. tostring(unchanged) .. "\n")
    file:write("receiptMatches=" .. tostring(receiptMatches) .. "\n")
    file:write("receiptKey=" .. key .. "\n")
    file:write("revision=" .. tostring(revision) .. "\n")
    file:write("coinCount=" .. tostring(coinCount) .. "\n")
    file:write("residentGridId=" .. tostring(trigger.event.gridId) .. "\n")
    file:write("omittedGridAccepted=true\nwrongGridRejected=" .. tostring(not wrongGrid) .. "\n")
    file:close()
  end, debug.traceback)
  if not ok then
    local file = assert(io.open(path .. "/offline_dispatch_replay.txt", "w"))
    file:write(tostring(err))
    file:close()
    error(err)
  end
end)
return result
