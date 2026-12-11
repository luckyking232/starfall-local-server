return function(result,u)
 local p=result.store.load();local s=p.historicalMiniGames['70060501']['70441001']
 assert(s.claimedTasks['70460101'] and not s.claimedTasks['70460102'] and s.miniDailyStat==ProtoEnum.TASK_STATE.REWARD)
 assert(u.count(p,21001001)==400 and u.count(p,21001002)==0 and u.count(p,21010102)==158)
 assert(ActorData.GetItemCount(21001001)==400 and ActorData.GetItemCount(21010102)==158)
 u.log('MINI1_NATIVE_TASK_CLAIMED task=70460101 flowerToken=400 wheat=0 material=158 onlyFirstTaskClaimed=true nativeCacheMatches=true revision='..result.store.revision())
end
