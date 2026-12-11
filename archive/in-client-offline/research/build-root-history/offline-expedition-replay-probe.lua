local path = CS.UnityEngine.Application.persistentDataPath
local function log(value)
  local file = io.open(path .. "/offline_expedition_replay_report.txt", "a")
  if file then
    file:write(tostring(value) .. "\n")
    file:close()
  end
end
local function energy(profile)
  for _, item in ipairs(profile.items) do
    if item.itemId == 21000004 then return item.count end
  end
  return 0
end
local ok, err = xpcall(function()
  local offline = assert(_G.OfflineExpeditionReplayBootstrap, "missing current bootstrap")
  local before = offline.store.load()
  local revision = offline.store.revision()
  local first = before.expeditionResults["expedition:5:1"]
  local second = before.expeditionResults["expedition:5:2"]
  assert(first and second, "missing real expedition result")
  local firstReplay = offline.battle.handlers.ChallengeStageReq({
    seqId = first.battleData.initData.seqId,
    stageId = first.stageId,
    sceneType = 6,
    win = first.win,
    battleData = first.battleData,
  })
  local secondReplay = offline.battle.handlers.ChallengeStageReq({
    seqId = second.battleData.initData.seqId,
    stageId = second.stageId,
    sceneType = 6,
    win = second.win,
    battleData = second.battleData,
  })
  assert(firstReplay.nextInitData.specialBattleIndex == 2, "first replay lost next wave")
  assert(secondReplay.nextInitData == nil, "second replay gained another wave")
  assert(secondReplay.currentChapter == 50900101, "local chapter changed")
  local after = offline.store.load()
  assert(offline.store.revision() == revision, "replay changed profile revision")
  assert(energy(after) == energy(before), "replay changed stamina")
  assert(after.actor.exp == before.actor.exp, "replay changed actor exp")
  assert(#after.expedition.records == 1, "replay duplicated expedition record")
  assert(after.expedition.curStage == 50110104, "replay changed expedition stage")
  for index, scene in ipairs(after.sceneInfos) do
    assert(scene.currentChapter == before.sceneInfos[index].currentChapter, "mainline chapter changed")
    assert(scene.currentStage == before.sceneInfos[index].currentStage, "mainline stage changed")
  end
  log("status=OK seqId=5 firstFrame=" .. tostring(first.battleData.totalFrame)
    .. " secondFrame=" .. tostring(second.battleData.totalFrame)
    .. " energy=" .. tostring(energy(after))
    .. " revision=" .. tostring(revision)
    .. " records=1 curStage=50110104 profileUnchanged=true")
end, debug.traceback)
if not ok then log("status=ERROR " .. tostring(err)) end
local originalEnterHome = ActorMgr.EnterHome
ActorMgr.EnterHome = function(...)
  originalEnterHome(...)
  LeanTween.delayedCall(8, function()
    if WinResConfig.NoticeWindow and UIMgr:IsWindowOpen(WinResConfig.NoticeWindow.name) then
      UIMgr:CloseWindow(WinResConfig.NoticeWindow.name)
    end
    ld("Expedition", function()
      OpenWindow(WinResConfig.ExpeditionWindow.name)
      LeanTween.delayedCall(2, function()
        OpenWindow(WinResConfig.ExpeditionBattleChoiceWindow.name)
      end)
    end)
  end)
end
