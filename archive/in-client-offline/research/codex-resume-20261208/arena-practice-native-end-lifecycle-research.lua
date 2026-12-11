return function(result,u)
 local p=result.store.load()
 assert(result.store.revision()==611 and not p.localArena,'unexpected arena business write during failed read-only route')
 if codexArenaLifecycleTrace then codexArenaLifecycleTrace.restore()end
 assert(codexArenaPracticeObserver);codexArenaPracticeObserver.finish()
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 u.log('ARENA_NATIVE_LIFECYCLE_RESEARCH_STOPPED acceptance=FAILED reason=original_hall_close_clears_scope revision=611 noBattlePrepared=true noBattleSubmitted=true noLocalArenaLedger=true allObserversRestored=true')
end
