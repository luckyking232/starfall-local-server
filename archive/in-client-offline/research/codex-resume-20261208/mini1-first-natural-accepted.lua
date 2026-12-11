return function(result,u)
 local p=result.store.load();local s=assert(p.historicalMiniGames['70060501']['70441001'])
 assert(#s.records==1 and s.records[1].point==780 and s.records[1].counts[1]==25 and s.records[1].counts[2]==14 and s.records[1].counts[3]==8)
 assert(s.completedHarvests==1 and s.miniDailyNum==1 and s.miniScore==780 and s.miniDailyScore==780 and s.miniHighScore==780 and s.miniDailyStat==ProtoEnum.TASK_STATE.FINISHED)
 assert(not p.historicalMiniGames['70060502'] and u.eq(p.items,codexMini1Observer.baseline.items))
 assert(UIMgr:GetTopWindow()==WinResConfig.ActivityMiniGameMainWindow.name)
 u.log('MINI1_NATIVE_FIRST_ACCEPTED records=1 point=780 counts=25,14,8 daily=1 eligibleDaily=true inventoryUnchanged=true otherHistoricalModeAbsent=true originalMainRestored=true revision='..result.store.revision())
end
