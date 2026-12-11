return function(result,u)
 assert(UIMgr:GetTopWindow()==WinResConfig.Activity2MiniGameMainWindow.name)
 local f=assert(io.open(CS.UnityEngine.Application.persistentDataPath..'/StarfallOffline/historical-mini2-research/profile.json','r'));local raw=f:read('a');f:close()
 _G.codexMiniThird={raw=raw,rev=result.store.revision(),requests=#codexMiniObserver.records,worlds=#codexGuardAudit}
 u.log('MINI_THIRD_START_ARMED revision='..result.store.revision()..' worlds='..#codexGuardAudit)
end
