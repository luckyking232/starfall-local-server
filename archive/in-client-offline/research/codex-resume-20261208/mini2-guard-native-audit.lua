return function(result,u)
 local function up(fn,name)
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==name then return i,v end end
 end
 local _,history=up(assert(codexMiniObserver).original,'historyUI')
 local _,open=up(assert(history).install_settings,'open')
 local _,installUI=up(assert(open),'install')
 local _,physics=up(assert(installUI),'physics')
 assert(physics,'actual historyUI physics instance missing')
 local install=physics.install
 if _G.codexGuardAudit then
  assert(#codexGuardAudit==0,'cannot replace active audit')
  physics.install=codexGuardAudit.install;install=physics.install
 end
 local audit={install=install,physics=physics,worlds={},classStep=World and World.step}
 _G.codexGuardAudit=audit
 physics.install=function(world)
  audit.classStep=audit.classStep or World.step
  local returned=table.pack(install(world))
  if not audit.worlds[world] then
   local guard=assert(rawget(world,'step'))
   local stepIndex,solver=up(guard,'step');local pendingIndex,pending=up(guard,'pending')
   assert(stepIndex and pendingIndex and pending>=0 and pending<.001 and rawget(world,'_offlineHistoricalMini2Physics'))
   local row={world=world,guard=guard,solver=solver,stepIndex=stepIndex,pendingIndex=pendingIndex,initialPending=pending,inputs=0,solves=0,inputTime=0,solverTime=0,micro=0,minInput=math.huge,minSolver=math.huge,maxSpeed=0,outsideSamples=0,loggedMicro=0}
   audit.worlds[world]=row;audit[#audit+1]=row
   debug.setupvalue(guard,stepIndex,function(self,dt,...)
    row.solves=row.solves+1;row.solverTime=row.solverTime+dt;row.lastSolver=dt;row.minSolver=math.min(row.minSolver,dt)
    return solver(self,dt,...)
   end)
   world.step=function(self,dt,...)
    row.inputs=row.inputs+1
    if type(dt)=='number' and dt>0 and dt<math.huge then row.inputTime=row.inputTime+dt;row.minInput=math.min(row.minInput,dt);if dt<.001 then row.micro=row.micro+1 end end
    local _,beforePending=debug.getupvalue(guard,pendingIndex);local prior=row.solves
    local r=table.pack(guard(self,dt,...))
    local _,afterPending=debug.getupvalue(guard,pendingIndex);row.pending=afterPending
    local speed=0;local outside=0
    for _,b in ipairs(world.bodies) do if b.bodyType==2 and not b._to_remove_ then
     speed=math.max(speed,math.abs(b.velX),math.abs(b.velY))
     if b.x~=b.x or b.y~=b.y or b.x<4 or b.x>14 or b.y < -12 or b.y>2 then outside=outside+1 end
    end end
    row.maxSpeed=math.max(row.maxSpeed,speed);row.outsideSamples=row.outsideSamples+outside
    if (dt<.001 or row.afterMicro) and row.loggedMicro<16 then
     row.loggedMicro=row.loggedMicro+1
     u.log(string.format('GUARD_NATIVE_SAMPLE world=%d frame=%d rawDt=%.17g unityDt=%.17g pendingBefore=%.17g pendingAfter=%.17g solverCalls=%d solverDt=%s maxSpeed=%.8f outside=%d',#audit,CS.UnityEngine.Time.frameCount,dt,CS.UnityEngine.Time.deltaTime,beforePending,afterPending,row.solves-prior,tostring(row.solves>prior and row.lastSolver or 'none'),speed,outside))
    end
    row.afterMicro=dt<.001
    return table.unpack(r,1,r.n)
   end
   u.log('GUARD_NATIVE_WORLD_INSTALLED number='..#audit..' pendingInitial='..pending..' originalClassUnchanged='..tostring(World.step==audit.classStep)..' solverSource='..debug.getinfo(solver).source..' guardSource='..debug.getinfo(guard).source)
  end
  return table.unpack(returned,1,returned.n)
 end
 if _G.codexLiveMini2World then physics.install(codexLiveMini2World) end
 u.log('GUARD_NATIVE_AUDIT_ARMED version=c01f0e7 noTimeOrPhysicsValuesChanged=true revision='..result.store.revision())
end
