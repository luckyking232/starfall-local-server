return function(result,u)
 local p=result.store.load();local count=0
 for _,c in ipairs(p.cardList) do assert(c.handBookReward==true);count=count+1 end
 for _,c in ipairs(ActorData.GetCardList()) do assert(c.handBookReward==true) end
 assert(count==47 and u.count(p,21000001)==3510)
 local receipt=p.processed_transactions['cardCollection:FetchHandBookRewardReq:89:142'];assert(#receipt.result.rewards==11)
 local sum=0;for _,r in ipairs(receipt.result.rewards) do assert(r.itemId==21000001 and r.count==20 and r.tupleType==1);sum=sum+r.count end
 assert(sum==220)
 u.log('NATIVE_REWARD_CHECK all47StoredAndCacheClaimed=true claimed11x20=220 opal=3510 revision='..result.store.revision())
end
