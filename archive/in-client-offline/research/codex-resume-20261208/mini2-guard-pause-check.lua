return function(result,u)
 local c=assert(package.loaded.Activity2_MiniGameController)
 local function up(fn,name)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==name then return v end end end
 local world=assert(up(c.DropReadyFruit,'world'));local row=assert(codexGuardAudit.worlds[world])
 assert(up(c.Pause,'pause')==true)
 local inputs=row.inputs;local _,pending=debug.getupvalue(row.guard,row.pendingIndex)
 LeanTween.delayedCall(1,function()
  local _,after=debug.getupvalue(row.guard,row.pendingIndex)
  assert(up(c.DropReadyFruit,'world')==world and row.inputs==inputs and after==pending and up(c.Pause,'pause')==true)
  u.log('GUARD_NATIVE_PAUSE sameWorld=true inputCountUnchanged='..inputs..' pendingPreserved='..pending..' originalPauseFlag=true revision='..result.store.revision())
 end)
end
