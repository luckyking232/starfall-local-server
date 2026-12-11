local reportPath = CS.UnityEngine.Application.persistentDataPath .. "/offline_battle_replay_report.txt"
local function report(ok, payload)
  local file = assert(io.open(reportPath, "w"))
  file:write("status=" .. (ok and "OK" or "ERROR") .. "\n")
  for key, value in pairs(payload) do
    file:write(tostring(key) .. "=" .. tostring(value) .. "\n")
  end
  file:close()
end
report(true, {stage = "probe-loaded"})
local ok, err = xpcall(function()
  local net = require("Net")
  local offline
  for index = 1, 64 do
    local name, value = debug.getupvalue(net.Send, index)
    if name == nil then
      break
    elseif name == "offline" then
      offline = value
      break
    end
  end
  assert(offline and offline.store and offline.battle, "missing current offline battle instance")
  local profile = offline.store.load()
  local original = assert(profile.battleResults and profile.battleResults["2"], "missing real seqId=2 battle result")
  local beforeText = offline.store.export_text()
  local beforeRevision = offline.store.revision()
  local response = offline.battle.handlers.ChallengeStageReq({
    seqId = 2,
    stageId = original.stageId,
    sceneType = original.sceneType,
    win = original.win,
    abort = false,
    battleData = original.battleData,
  }, {sequence = 2})
  local afterProfile = offline.store.load()
  local processedBattleCount = 0
  for _ in pairs(afterProfile.processed_battles or {}) do
    processedBattleCount = processedBattleCount + 1
  end
  report(true, {
    seqId = 2,
    stageId = response.stageId,
    sceneType = response.sceneType,
    win = response.win,
    firstPass = response.firstPass,
    sameResult = response.firstPass == original.firstPass and response.win == original.win
      and response.stageId == original.stageId and response.sceneType == original.sceneType,
    profileUnchanged = offline.store.export_text() == beforeText,
    revisionBefore = beforeRevision,
    revisionAfter = offline.store.revision(),
    processedBattleCount = processedBattleCount,
  })
end, debug.traceback)
if not ok then
  report(false, {error = tostring(err)})
end
