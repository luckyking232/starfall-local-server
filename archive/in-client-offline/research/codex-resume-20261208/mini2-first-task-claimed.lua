return function(result,u)
 local p=result.store.load();local s=p.historicalMiniGames['70060502']['70441002']
 assert(s.claimedTasks['70460201'] and not s.claimedTasks['70460202'])
 assert(u.count(p,21001002)==400 and u.count(p,21010102)==158 and u.count(p,21000001)==3510)
 assert(ActorData.GetItemCount(21001002)==400 and ActorData.GetItemCount(21010102)==158)
 u.log('MINI_FIRST_TASK_CLAIMED task=70460201 wheat=400 material=158 opal=3510 secondTaskUnclaimed=true nativeCacheMatches=true revision='..result.store.revision())
end
