return function(result,util)
 local w=assert(package.loaded.FormationWindow);local stage,scene
 for i=1,debug.getinfo(w.ClickBattle).nups do local n,v=debug.getupvalue(w.ClickBattle,i);if n=="stageConfig" then stage=v elseif n=="sceneType" then scene=v end end
 assert(stage and stage.id==50110102 and scene==1,"positive control window is not mainline")
 local send=Net.Send;assert(debug.getinfo(send).source=="OfflineBootstrap")
 local path=CS.UnityEngine.Application.persistentDataPath
 local function record(name,msg)
  local ok,body=pcall(require("pb").encode,name,msg)
  if ok then local f=assert(io.open(path.."/offline_battle_control_"..name..".pb","wb"));f:write(body);f:close();util.log("nativeBattleControlPb name="..name.." bytes="..#body)
  else util.log("nativeBattleControlCaptureUnavailable="..tostring(body)) end
 end
 local capture
 capture=function(name,msg,...)
  if name~="PrepareBattleReq" and name~="ChallengeStageReq" then return send(name,msg,...) end
  Net.Send=send
  assert(msg.stageId==50110102 and msg.sceneType==1,"unexpected control request")
  record(name,msg)
  local before=result.store.load();local energy=util.count(before,COMMON_ITEM_ID.ENERGY)
  local value=send(name,msg,...)
  local after=result.store.load()
  if name=="PrepareBattleReq" then
   assert(util.count(after,COMMON_ITEM_ID.ENERGY)==energy-5,"main control energy cost mismatch")
   util.log("nativeMainlinePrepared=true energy="..energy.."->"..util.count(after,COMMON_ITEM_ID.ENERGY).." nextBattleSeq="..after.nextBattleSeqId.." revision="..result.store.revision())
   Net.Send=capture
  else
   local b=msg.battleData or {};local cached=assert(after.battleResults[tostring(msg.seqId)] or after.battleResults[msg.seqId])
   util.log("nativeMainlineFinished=true seqId="..msg.seqId.." win="..tostring(msg.win).." abort="..tostring(msg.abort).." frames="..tostring(b.totalFrame).." damage="..tostring(b.totalDamage).." kills="..tostring(b.killMobCount).." firstPass="..tostring(cached.firstPass).." revision="..result.store.revision())
   local revision=result.store.revision();local file=path.."/StarfallOffline/seals-ui-research/profile.json";local bytes=CS.System.IO.File.ReadAllText(file)
   assert(util.eq(result.battle.handlers.ChallengeStageReq(msg),cached),"native main control receipt replay changed")
   assert(revision==result.store.revision() and util.eq(after,result.store.load()) and bytes==CS.System.IO.File.ReadAllText(file),"native main control replay wrote profile")
   util.log("nativeMainlineImmediateReplay=true profileBytesUnchanged=true bareProductionNet="..tostring(Net.Send==send))
  end
  return value
 end
 Net.Send=capture
 util.log("nativeMainlineControlCaptureArmed=true actualStageChecked=true")
end
