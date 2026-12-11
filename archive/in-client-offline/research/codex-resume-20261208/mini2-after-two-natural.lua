return function(result,u)
 local p=result.store.load();local s=assert(p.historicalMiniGames['70060502']['70441002'])
 assert(#s.records==2 and s.records[1].point==1237 and s.records[2].point==788)
 assert(s.miniScore==2025 and s.miniDailyScore==2025 and s.miniHighScore==1237 and s.miniDailyNum==2 and s.completedHarvests==2)
 assert(s.miniDailyStat==ProtoEnum.TASK_STATE.FINISHED and u.eq(p.items,codexMiniObserver.baseline.items))
 assert(UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameMainWindow.name) and not UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameWindow.name))
 u.log('MINI_TWO_NATURAL_ACCEPTED records=2 scores=1237,788 total=2025 high=1237 daily=2 inventoryUnchangedBeforeClaim=true invalidDiagnostic858NotSubmitted=true revision='..result.store.revision())
end
