return function(result,util)
 local send=Net.Send;assert(debug.getinfo(send).source=="OfflineBootstrap")
 local file=CS.UnityEngine.Application.persistentDataPath.."/StarfallOffline/seals-ui-research/profile.json"
 local watch={GetGachaInfoReq=true,GetGachaRecordsReq=true,DoGachaReq=true}
 Net.Send=function(name,msg,...)
  if not watch[name] then return send(name,msg,...) end
  local before=result.store.load();local revision=result.store.revision();local bytes=CS.System.IO.File.ReadAllText(file)
  local value=send(name,msg,...)
  assert(revision==result.store.revision() and bytes==CS.System.IO.File.ReadAllText(file) and util.eq(before,result.store.load()),"native gacha RPC wrote profile "..name)
  util.log("nativeGachaRpc="..name.." revision="..revision.." profileBytesUnchanged=true mode="..tostring(msg and msg.gachaMode).." pool="..tostring(msg and msg.poolId))
  LeanTween.delayedCall(.25,function()
   util.log("nativeGachaAfterResponse name="..name.." profileBytesUnchanged="..tostring(revision==result.store.revision() and bytes==CS.System.IO.File.ReadAllText(file) and util.eq(before,result.store.load())))
  end)
  return value
 end
 util.log("nativeGachaObserverInstalled=true sourceWasExactProduction=true")
 ld("Lottery",function()
  LotteryService.GetGachaInfoReq(true,function() OpenWindow(WinResConfig.LotteryWindow.name) end)
 end)
end
