return function(result,u)
 local p=result.store.load();local s=p.historicalMiniGames['70060502']['70441002']
 assert(s.claimedTasks['70460201'] and s.claimedTasks['70460202'] and not s.claimedTasks['70460203'])
 assert(u.count(p,21001002)==700 and u.count(p,21010102)==168 and u.count(p,21000001)==3510)
 assert(ActorData.GetItemCount(21001002)==700 and ActorData.GetItemCount(21010102)==168)
 assert(#s.records==2 and s.miniDailyNum==2 and s.miniDailyStat==ProtoEnum.TASK_STATE.REWARD)
 u.log('MINI_SECOND_TASK_CLAIMED task=70460202 wheat=700 material=168 opal=3510 onlyFirstTwoClaimed=true nativeCacheMatches=true revision='..result.store.revision())
end
