return function(result,util)
 local send=Net.Send
 assert(debug.getinfo(send).source=="OfflineBootstrap","expected bare production send")
 Net.Send=function(name,...)
  if name~="SealBigLevelupReq" then return send(name,...) end
  Net.Send=send
  local wall, cpu=CS.UnityEngine.Time.realtimeSinceStartup,os.clock()
  local value=send(name,...)
  local wallMs=(CS.UnityEngine.Time.realtimeSinceStartup-wall)*1000
  local cpuMs=(os.clock()-cpu)*1000
  util.log(string.format("nativeGrowthUnityElapsedMs=%.2f processCpuMs=%.2f bareSendRestored=%s",wallMs,cpuMs,tostring(Net.Send==send)))
  LeanTween.delayedCall(.001,function() util.log(string.format("nativeGrowthNextFrameDeltaMs=%.2f",CS.UnityEngine.Time.unscaledDeltaTime*1000)) end)
  return value
 end
 util.log("armedOneShotUnityTiming=true instrumentationOnly=true")
end
