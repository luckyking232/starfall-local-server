return function(result,u)
 local a=codexGuardAudit;local s=assert(a[#a]);local c=package.loaded.Activity2_MiniGameController
 local function up(fn,key)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end end
 assert(up(c.DropReadyFruit,'world')==s.world)
 _G.codexMiniBackground={world=s.world,inputs=s.inputs,session=result.transactionSession,revision=result.store.revision(),before=result.store.load()}
 u.log('MINI_BACKGROUND_ARMED world='..#a..' inputs='..s.inputs..' session='..result.transactionSession..' revision='..result.store.revision())
end
