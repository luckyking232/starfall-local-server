return function(result,u)
 local observer=assert(_G.codexExpObserver);assert(#observer.records==6)
 assert(observer.raw()==observer.baseline and result.store.revision()==observer.revision)
 Net.Send=observer.originalSend;Net.LuaMsgDispatcher=observer.originalDispatch;_G.codexExpObserver=nil
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 UIMgr:CloseWindow(WinResConfig.ExpeditionWindow.name)
 LeanTween.delayedCall(1,function()
  u.log('EXP_MANUAL_DIAGNOSTIC_CLOSE expeditionOpen='..tostring(UIMgr:IsWindowOpen(WinResConfig.ExpeditionWindow.name))..' expeditionInList='..tostring(UIMgr:IsWindowInList(WinResConfig.ExpeditionWindow.name))..' HomeOpen='..tostring(UIMgr:IsWindowOpen(WinResConfig.HomeWindow.name))..' HomeInList='..tostring(UIMgr:IsWindowInList(WinResConfig.HomeWindow.name))..' bareProductionNet=true dispatcherRestored=true revision='..result.store.revision()..' notProductFix=true')
 end)
end
