return function(result,u)
 local c=assert(package.loaded.Activity2_MiniGameController)
 local world
 for i=1,debug.getinfo(c.DropReadyFruit).nups do local n,v=debug.getupvalue(c.DropReadyFruit,i);if n=='world' then world=v end end
 assert(world)
 local step=assert(rawget(world,'step'))
 local row={marker=rawget(world,'_offlineHistoricalMini2Physics'),source=debug.getinfo(step).source,upvalues={}}
 for i=1,debug.getinfo(step).nups do local n,v=debug.getupvalue(step,i);row.upvalues[#row.upvalues+1]={name=n,kind=type(v),value=type(v)=='number' and v or tostring(v)} end
 u.log('GUARD_LIVE_INSPECT '..Json.encode(row)..' auditedWorlds='..#codexGuardAudit)
 _G.codexLiveMini2World=world
end
