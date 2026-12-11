return function(result,u)
 local o=assert(codexArenaGuard);assert(o.done and o.summary.status=='complete' and #o.reports==6)
 for _,name in ipairs({'BattleMgr','BattleData','BattleControl','BattleScene','TableData','ProtoEnum','MessageSendToGameServer','IsBattleServer','IsBattleTest'})do
  assert(rawequal(o.references[name],rawget(_G,name)),'native original/nil global changed '..name)
 end
 assert(o.summary.wholeProfileBytesUnchanged and o.summary.revisionUnchanged and o.summary.originalTopUnchanged and result.store.revision()==o.revision)
 u.log('ARENA_NATIVE_GUARD_POSTCHECK status=OK explicitNilAndNonNilGlobalReferencesChecked=9 sixActualNativeCases=true noOutcomeOnCollisionOrUnknownJob=true revision='..o.revision)
end
