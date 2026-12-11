return function(result,u)
 local a=assert(_G.codexGuardAudit)
 for i,s in ipairs(a) do
  local _,pending=debug.getupvalue(s.guard,s.pendingIndex)
  assert(pending>=0 and pending<.001)
  assert(math.abs(s.initialPending+s.inputTime-s.solverTime-pending)<1e-7,'native time balance differs')
  u.log(string.format('GUARD_NATIVE_STATUS world=%d inputs=%d solves=%d rawMin=%.17g solverMin=%.17g micro=%d rawTotal=%.17g solverTotal=%.17g pending=%.17g balanceError=%.17g maxSpeed=%.8f outsideSamples=%d revision=%d',i,s.inputs,s.solves,s.minInput,s.minSolver,s.micro,s.inputTime,s.solverTime,pending,math.abs(s.initialPending+s.inputTime-s.solverTime-pending),s.maxSpeed,s.outsideSamples,result.store.revision()))
 end
 local c=package.loaded.Activity2_MiniGameController
 local function up(fn,k)for j=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,j);if n==k then return v end end end
 local w=package.loaded.Activity2MiniGameWindow
 local ui=w and up(w.InitBtn,'uis')
 if ui then
  for _,key in ipairs({'score','controller'}) do local v=up(w.InitBtn,key);u.log('GUARD_GAME_UPVALUE key='..key..' value='..tostring(v)) end
 end
 u.log('GUARD_NATIVE_WINDOW game='..tostring(UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameWindow.name))..' submit='..tostring(UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameSubmitWindow.name))..' paused='..tostring(c and up(c.Pause,'pause'))..' top='..tostring(UIMgr:GetTopWindow()))
end
