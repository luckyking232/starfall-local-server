local path=CS.UnityEngine.Application.persistentDataPath
local result=assert(loadfile(path.."/o.battle-evidence-acceptance.lua"))()
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function log(s) local f=assert(io.open(path.."/offline_battle_control_cold_report.txt","a"));f:write(os.time().." "..s.."\n");f:close() end
LeanTween.delayedCall(19.5,function()
 local ok,err=xpcall(function()
  local expected=require("OfflineProfile").new_store("battle-control-cold-expected").load()
  local before=result.store.load();local revision=result.store.revision()
  for _,key in ipairs({"actor","items","cardList","sceneInfos","chapters","teams","badges","wearInfos","battleResults","processed_battles","gacha","gachaInfo","gachaRecords","storyData"}) do assert(eq(before[key],expected[key]),"native battle cold changed "..key) end
  local f=assert(io.open(path.."/offline_battle_control_ChallengeStageReq.pb","rb"));local raw=f:read("a");f:close()
  local msg=require("pb").decode("ChallengeStageReq",raw);assert(msg.stageId==50110102 and msg.seqId==7 and msg.win)
  local receipt=assert(before.battleResults[tostring(msg.seqId)] or before.battleResults[msg.seqId])
  local file=path.."/StarfallOffline/seals-ui-research/profile.json";local bytes=CS.System.IO.File.ReadAllText(file)
  assert(eq(result.battle.handlers.ChallengeStageReq(msg),receipt),"native battle receipt changed after cold")
  assert(eq(before,result.store.load()) and revision==result.store.revision() and bytes==CS.System.IO.File.ReadAllText(file),"native battle cold replay wrote profile")
  assert(receipt.win and receipt.firstPass==false and receipt.battleData.totalFrame==854 and receipt.battleData.killMobCount==3)
  assert(debug.getinfo(Net.Send).source=="OfflineBootstrap")
  log("status=OK version=a9e0258 oldSession=87 newSession="..result.transactionSession.." battleSeq=7 stage=50110102 win=true firstPass=false frames=854 kills=3 profileBytesUnchanged=true businessFieldsUnchanged=true receiptMatches=true revision="..revision.." rawNativePbBytes="..#raw)
 end,debug.traceback)
 if not ok then log("ERROR "..err);error(err) end
end)
return result
