return function(result,u)
 local a=assert(codexMini1Lifecycle)
 if a.watch then UpdateManager.RemoveUpdateHandler(a.watch) end
 local name='ActivityMiniGameCountdownWindow';local row=assert(a[name])
 row.seenOpen=UIMgr:IsWindowInList(WinResConfig[name].name);row.closeSeen=false;row.absentSeen=false
 local function watch()
  if UIMgr:IsWindowInList(WinResConfig[name].name) then row.seenOpen=true
  elseif row.seenOpen and not row.absentSeen then
   row.absentSeen=true
   u.log('MINI1_NATIVE_COUNTDOWN_REMOVAL firstObservableAbsentFrame='..CS.UnityEngine.Time.frameCount..' luaOnCloseAlreadyDelivered='..tostring(row.closeSeen)..' luaCloseFrame='..tostring(row.closeFrame))
   UpdateManager.RemoveUpdateHandler(watch)
  end
 end
 a.watch=watch;UpdateManager.AddUpdateHandler(watch)
 u.log('MINI1_NATIVE_FRAME_WATCH_CORRECTION onlyCountdownRowIterated=true previousDictionaryWatchFunctionEntryRemoved=true noProductionChanges=true revision='..result.store.revision())
end
