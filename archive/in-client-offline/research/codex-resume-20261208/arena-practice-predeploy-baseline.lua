return function(result,u)
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 assert(UIMgr:GetTopWindow()==WinResConfig.HomeWindow.name)
 assert(not codexMini1Calibration)
 assert((not codexArenaNative or codexArenaNative.done)and(not codexArenaGuard or codexArenaGuard.done))
 local p=result.store.load()
 assert(result.store.revision()==606 and not p.localArena and not p.historicalMiniGames)
 u.log('ARENA_PRACTICE_PREDEPLOY_BASELINE actualTop=HomeWindow revision=606 bareProductionNet=true noMini1Ledger=true noArenaDomain=true oldNativeSolverHandlersFinished=true')
end
