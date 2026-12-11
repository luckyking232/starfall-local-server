return function(result,util)
 local send=Net.Send;assert(debug.getinfo(send).source=="OfflineBootstrap")
 Net.Send=function(name,msg,...)
  if name~="PrepareBattleReq" then return send(name,msg,...) end
  Net.Send=send
  assert(msg.sceneType==11 and msg.stageId==50130101,"unexpected native battle request")
  local file=CS.UnityEngine.Application.persistentDataPath.."/StarfallOffline/seals-ui-research/profile.json"
  local bytes=CS.System.IO.File.ReadAllText(file);local before=result.store.load();local revision=result.store.revision()
  local value=send(name,msg,...)
  assert(bytes==CS.System.IO.File.ReadAllText(file) and revision==result.store.revision() and util.eq(before,result.store.load()),"resource prepare wrote before response")
  util.log("nativeResourcePrepareReached=true stage=50130101 scene=11 revision="..revision.." synchronousProfileBytesUnchanged=true bareSendRestored="..tostring(Net.Send==send))
  LeanTween.delayedCall(.25,function()
   assert(bytes==CS.System.IO.File.ReadAllText(file) and revision==result.store.revision() and util.eq(before,result.store.load()),"resource prepare response wrote profile")
   util.log("nativeResourcePrepareAfterResponseProfileBytesUnchanged=true noEnergyOrFirstRewardConsumed=true revision="..revision)
  end)
  return value
 end
 util.log("resourcePrepareGuardArmed=true exactProductionSourceChecked=true")
end
