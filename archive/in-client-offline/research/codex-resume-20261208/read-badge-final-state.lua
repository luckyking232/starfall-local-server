return function(result,util)
 local uid=800000000000000502
 local persisted
 for _,r in ipairs(result.store.load().badges) do if r.badgeUid==uid then persisted=r end end
 local cached=assert(ActorData.GetBadgeInfoByUid(uid))
 assert(persisted and persisted.level==1 and persisted.exp==190)
 assert(util.eq(persisted,cached),"original badge cache differs")
 util.log("badgeStable uid="..uid.." level="..cached.level.." exp="..cached.exp.." mainLevel="..cached.attributeLevels[cached.mainAttribute].." gold="..ActorData.GetItemCount(21000003).." highStone="..ActorData.GetItemCount(21010103).." normalStone="..ActorData.GetItemCount(21010101).." topStone="..ActorData.GetItemCount(21010104).." runtimeMatches=true")
end
