return function(result,u)
 local p=result.store.load();local state=assert(p.historicalMiniGames['70060502']['70441002'])
 assert(#state.records==1 and state.records[1].point==1237 and state.miniDailyNum==1 and state.completedHarvests==1)
 assert(state.miniScore==1237 and state.miniHighScore==1237 and state.miniDailyScore==1237 and state.miniDailyStat==ProtoEnum.TASK_STATE.FINISHED)
 assert(u.eq(p.items,codexMiniObserver.baseline.items))
 assert(#codexGuardAudit==2 and codexGuardAudit[2].initialPending==0)
 local c=package.loaded.Activity2_MiniGameController;local world
 for i=1,debug.getinfo(c.DropReadyFruit).nups do local n,v=debug.getupvalue(c.DropReadyFruit,i);if n=='world' then world=v end end
 assert(world==codexGuardAudit[2].world and world~=codexGuardAudit[1].world)
 assert(UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameWindow.name) and not UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameSubmitWindow.name))
 u.log('MINI_FIRST_NATURAL_ACCEPTED point=1237 records=1 daily=1 total=1237 dailyRewardEligible=true inventoryUnchanged=true originalAgainOpenedNewWorld=true newPendingZero=true revision='..result.store.revision())
end
