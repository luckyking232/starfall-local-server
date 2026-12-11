local path = CS.UnityEngine.Application.persistentDataPath
local slot = assert(io.open(path .. "/StarfallOffline/profile-slot.txt", "r"))
assert(slot:read("a") == "frost-research", "refusing to use non-research profile")
slot:close()
local result = assert(loadfile(path .. "/o.codex-formal.lua"))()
local function eq(a,b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
LeanTween.delayedCall(15,function()
  local ok,err=xpcall(function()
    local before=result.store.load()
    assert(before.testFixture.localSimulation, "missing research marker")
    local info=result.frost.get_info()
    local first=info.stages[1]
    assert(first.stageId==50190001 and first.score==6088 and first.buffLayer==57, "genuine battle progress was not restored")
    for _,id in ipairs({1001,1101,1102,1103}) do assert(first.targets[id]==2, "missing claimed target") end
    local revision=result.store.revision()
    local replayFrost=require("OfflineFrost").new(result.store,85)
    for _,pair in ipairs({{1001,60},{1101,69},{1102,78},{1103,85}}) do
      local key="frost:BuffStageRewardReq:85:"..pair[2]..":50190001:"..pair[1]
      local receipt=assert(before.processed_transactions[key], "missing original UI receipt")
      local repeated=replayFrost.handlers.BuffStageRewardReq({rewardStage=50190001,rewardId=pair[1]},{sequence=pair[2]})
      assert(eq(repeated,receipt.result), "reward receipt changed after restart")
    end
    local battle=assert(before.battleResults["7"] or before.battleResults[7])
    replayFrost.challenge({seqId=7,stageId=50190001,sceneType=8,win=battle.win,battleData=battle.battleData})
    assert(eq(before,result.store.load()), "restart replay changed profile")
    assert(revision==result.store.revision(), "restart replay wrote a revision")
    local counts={}
    for _,item in ipairs(before.items) do counts[item.itemId]=(counts[item.itemId] or 0)+item.count end
    local f=assert(io.open(path.."/offline_frost_codex_cold_report.txt","w"))
    f:write("status=OK\nprofileUnchanged=true\nreceiptMatches=true\nrewardReplays=4\nbattleSeq=7\nrevision="..revision.."\nscore=6088\nbuffLayer=57\nclaimedTargets=4\nopal="..(counts[21000001] or 0).."\ngold="..(counts[21000003] or 0).."\nmaterial="..(counts[21010103] or 0).."\n")
    f:close()
    ld("FrostDungeon",function()
      FrostDungeonService.GetFrostDungeonInfoReq(function()
        OpenWindow(WinResConfig.FrostDungeonWindow.name)
        LeanTween.delayedCall(3,function() OpenWindow(WinResConfig.FrostDungeonRewardWindow.name) end)
      end)
    end)
  end,debug.traceback)
  if not ok then
    local f=assert(io.open(path.."/offline_frost_codex_cold_report.txt","w"));f:write("ERROR "..tostring(err));f:close();error(err)
  end
end)
return result
