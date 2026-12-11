return function(result,util)
 local send=Net.Send
 assert(debug.getinfo(send).source:find("OfflineBootstrap",1,true),"expected bare production send")
 local ok,test=pcall(function() return CS.System.Diagnostics.Stopwatch.StartNew() end)
 if not ok then util.log("nativeTimingUnavailable="..tostring(test));return end
 test:Stop()
 Net.Send=function(name,...)
  if name~="SealBigLevelupReq" then return send(name,...) end
  Net.Send=send
  local watch=CS.System.Diagnostics.Stopwatch.StartNew()
  local value=send(name,...)
  watch:Stop()
  util.log(string.format("nativeGrowthSyncMs=%.2f bareSendRestored=%s",watch.Elapsed.TotalMilliseconds,tostring(Net.Send==send)))
  LeanTween.delayedCall(.001,function() util.log(string.format("nativeGrowthNextFrameDeltaMs=%.2f",CS.UnityEngine.Time.unscaledDeltaTime*1000)) end)
  return value
 end
 util.log("armedOneShotNativeTiming=true instrumentationOnly=true")
end
