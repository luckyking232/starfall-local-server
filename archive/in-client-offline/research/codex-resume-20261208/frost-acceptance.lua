local path = CS.UnityEngine.Application.persistentDataPath
local f = assert(io.open(path .. "/StarfallOffline/profile-slot.txt", "r"))
assert(f:read("a") == "frost-research", "refusing to touch a non-research profile")
f:close()
local result = assert(loadfile(path .. "/o.codex-formal.lua"))()
assert(result.store.load().testFixture.localSimulation == true, "missing research marker")
local function equal(a,b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
local function log(s)
  local f = assert(io.open(path .. "/offline_frost_codex_report.txt", "a"))
  f:write(tostring(os.time()) .. " " .. s .. "\n")
  f:close()
  print("[CodexFrost] " .. s)
end
local originalSend = Net.Send
Net.Send = function(name,msg,rspCallback,errorCallback,msgSequence,isResend)
  local sequence = msgSequence or Net.msgSequence
  local value = originalSend(name,msg,rspCallback,errorCallback,msgSequence,isResend)
  if name == "BuffStageRewardReq" then
    local current = result.store.load()
    local revision = result.store.revision()
    local key = "frost:BuffStageRewardReq:" .. result.transactionSession .. ":" .. sequence .. ":" .. msg.rewardStage .. ":" .. msg.rewardId
    local receipt = assert(current.processed_transactions[key], "missing real UI receipt")
    local repeated = result.frost.handlers.BuffStageRewardReq(msg,{sequence=sequence})
    assert(equal(current,result.store.load()), "reward replay changed profile")
    assert(revision == result.store.revision(), "reward replay changed revision")
    assert(equal(repeated,receipt.result), "reward replay changed response")
    log("rewardStage=" .. msg.rewardStage .. " rewardId=" .. msg.rewardId .. " sequence=" .. sequence .. " session=" .. result.transactionSession .. " revision=" .. revision .. " profileUnchanged=true receiptMatches=true")
  end
  return value
end
LeanTween.delayedCall(15,function()
  local ok,err = xpcall(function()
    local before = result.store.load()
    local revision = result.store.revision()
    local battleResult = assert(before.battleResults["7"] or before.battleResults[7])
    assert(battleResult.stageId == 50190001 and battleResult.win, "missing genuine frost win")
    result.frost.challenge({seqId=7,stageId=50190001,sceneType=8,win=battleResult.win,battleData=battleResult.battleData})
    assert(equal(before,result.store.load()), "battle replay changed profile")
    assert(revision == result.store.revision(), "battle replay changed revision")
    log("battleSeq=7 profileUnchanged=true revision=" .. revision)
    ld("FrostDungeon",function()
      FrostDungeonService.GetFrostDungeonInfoReq(function()
        OpenWindow(WinResConfig.FrostDungeonWindow.name)
        log("originalFrostWindowRequested")
      end)
    end)
  end,debug.traceback)
  if not ok then log("ERROR " .. tostring(err)); error(err) end
end)
return result
