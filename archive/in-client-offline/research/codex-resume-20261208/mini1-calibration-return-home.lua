return function(result,u)
 assert(not codexMini1Calibration and debug.getinfo(Net.Send).source=='OfflineBootstrap')
 local base=CS.UnityEngine.Application.persistentDataPath
 local function raw()local f=assert(io.open(base..'/StarfallOffline/mini1-ui-calibration/profile.json','r'));local s=f:read('a');f:close();return s end
 local before,rev=raw(),result.store.revision()
 if UIMgr:IsWindowOpen(WinResConfig.ActorInfoWindow.name) then UIMgr:CloseWindow(WinResConfig.ActorInfoWindow.name) end
 LeanTween.delayedCall(1,function()
  assert(UIMgr:GetTopWindow()==WinResConfig.HomeWindow.name and before==raw() and rev==result.store.revision())
  u.log('MINI1_CAL_HOME diagnosticCloseSettings=true actualTop=HomeWindow wholeProfileBytesUnchanged=true bareProductionNet=true revision='..rev)
 end)
end
