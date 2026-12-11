return function(result,u)
 local p=result.store.load();local s=p.historicalMiniGames['70060501']['70441001']
 assert(s.miniDailyStat==ProtoEnum.TASK_STATE.REWARD and s.miniScore==780 and #s.records==1)
 assert(u.count(p,21001001)==100 and u.count(p,21001002)==0 and u.count(p,21010102)==148)
 assert(ActorData.GetItemCount(21001001)==100)
 u.log('MINI1_NATIVE_DAILY_CLAIMED flowerToken=100 wheat=0 material=148 claimedState=REWARD originalInventoryCacheMatches=true revision='..result.store.revision())
end
