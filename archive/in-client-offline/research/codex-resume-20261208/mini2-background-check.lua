return function(result,u)
 local p=assert(codexMiniBackground);local c=package.loaded.Activity2_MiniGameController;local world
 for i=1,debug.getinfo(c.DropReadyFruit).nups do local n,v=debug.getupvalue(c.DropReadyFruit,i);if n=='world' then world=v end end
 assert(world==p.world and result.transactionSession==p.session and result.store.revision()==p.revision and u.eq(result.store.load(),p.before))
 local s=assert(codexGuardAudit.worlds[world]);assert(s.inputs>=p.inputs)
 u.log('MINI_BACKGROUND_RESUMED sameOriginalWorld=true sameSession=true completedLedgerAndInventoryUnchanged=true inputsBefore='..p.inputs..' inputsAfter='..s.inputs..' revision='..p.revision)
end
