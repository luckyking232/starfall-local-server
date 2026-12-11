return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath
 local function raw()local f=assert(io.open(base..'/StarfallOffline/historical-mini2-research/profile.json','r'));local s=f:read('a');f:close();return s end
 local before,rev,top=raw(),result.store.revision(),UIMgr:GetTopWindow()
 local t=CS.UnityEngine.Time.realtimeSinceStartup
 local summary=assert(loadfile(base..'/arena-private-raw-abi/native-abi-probe.lua'))()(base..'/arena-private-raw-abi')
 summary.runtimeVersion=_VERSION;summary.elapsedSeconds=CS.UnityEngine.Time.realtimeSinceStartup-t
 summary.wholeProfileBytesUnchanged=before==raw() and rev==result.store.revision()
 summary.originalTopUnchanged=top==UIMgr:GetTopWindow()
 u.log('ARENA_NATIVE_RAW_ABI '..Json.encode(summary))
 assert(summary.modules.BaseArenaLevel.status=='ok' and summary.modules.BattleMgr.status=='ok' and summary.liveGlobalsUnchanged and summary.wholeProfileBytesUnchanged and summary.originalTopUnchanged)
end
