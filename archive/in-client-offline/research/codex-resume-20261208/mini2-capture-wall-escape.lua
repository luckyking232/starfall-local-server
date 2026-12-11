return function(result,u)
 assert(not _G.codexSecondPhysicsMonitor)
 local c=assert(package.loaded.Activity2_MiniGameController)
 local function up(fn,key)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end end
 local world=assert(up(c.DropReadyFruit,'world'));local row=assert(codexGuardAudit.worlds[world]);local original=world.step
 local create=assert(up(c.CreateReadyFruit,'CreateFruit'));local fruits=assert(up(create,'fruits'))
 local function copy(v,depth)
  if type(v)~='table' then if type(v)=='number' or type(v)=='string' or type(v)=='boolean' then return v end;return end
  if depth<=0 then return end
  local r={};for k,value in pairs(v) do if type(k)=='number' or type(k)=='string' then local x=copy(value,depth-1);if x~=nil then r[k]=x end end end;return r
 end
 local function body(b)
  local r={}
  for k,v in pairs(b) do
   if type(v)=='number' or type(v)=='boolean' or type(v)=='string' then r[k]=v
   elseif k=='aabb' or k=='center' or k=='last' or k=='vertices' or k=='normals' then r[k]=copy(v,4) end
  end
  return r
 end
 local function snapshot()
  local list={};for _,b in ipairs(world.bodies) do list[#list+1]=body(b) end
  local arbs={};local cm=world.collideManager
  for j=1,cm.arbiterCount do local a=cm.arbiters[j]
   local t={bodyA=a.bodyA.id,bodyB=a.bodyB.id,key=a.key,overlap=a.overlap,normal=copy(a.normal,3),tangent=copy(a.tangent,3),contacts={}}
   for _,contact in ipairs(a.contacts) do t.contacts[#t.contacts+1]=copy(contact,3) end
   arbs[#arbs+1]=t
  end
  local f={};for _,fruit in ipairs(fruits) do f[#f+1]={bodyId=fruit.body.id,level=fruit.level,ready=fruit==up(c.DropReadyFruit,'readyFruit')} end
  return {bodies=list,BODY_SN_SEED=world.BODY_SN_SEED,penetrated=copy(cm.penetrated,3),arbiters=arbs,fruits=f}
 end
 local ring={};local n=0;local candidate={};local firstCross;local captured=false;local remaining
 local artifact={format='mini2-real-wall-escape-v1',commit='c01f0e77ee0b93734bead3b8ffd04094bccae80b',frames=ring,world={gravityX=world.gravityX,gravityY=world.gravityY,allowSleep=world.allowSleep,timeToSleep=world.timeToSleep,minSleepVelSq=world.minSleepVelSq,minSleepVelAng=world.minSleepVelAng,solveIterations=world.solveIterations}}
 local function flush()
  if captured then return end;captured=true
  artifact.firstCross=firstCross;artifact.candidates=candidate
  local file=assert(io.open(CS.UnityEngine.Application.persistentDataPath..'/mini2-second-physics-failure.json','w'));local raw=Json.encode(artifact);file:write(raw);file:close()
  u.log('MINI_SECOND_FAILURE_CAPTURED frames='..#ring..' bytes='..#raw..' firstCrossFrame='..tostring(firstCross and firstCross.frame)..' firstOuterFrame='..tostring(artifact.firstOuterFrame)..' worldNumber='..#codexGuardAudit..' noTimeOrPhysicsValuesChanged=true revision='..result.store.revision())
 end
 world.step=function(self,dt,...)
  if captured then return original(self,dt,...) end
  n=n+1
  local frame={n=n,frame=CS.UnityEngine.Time.frameCount,rawDt=dt,unityDt=CS.UnityEngine.Time.deltaTime,timeScale=CS.UnityEngine.Time.timeScale,before=snapshot()}
  local oldSolves=row.solves;local returned=table.pack(original(self,dt,...))
  frame.solverCalls=row.solves-oldSolves;frame.solverDt=frame.solverCalls>0 and row.lastSolver or 0;frame.pending=row.pending;frame.after=snapshot()
  ring[#ring+1]=frame;if #ring>150 then table.remove(ring,1) end
  local outside=false
  for _,b in ipairs(world.bodies) do if b.bodyType==2 and not b._to_remove_ then
   if b.x<5.377942-0.02 or b.x>12.414424+0.02 or b.y < -9.642108-0.02 or b.y>0.219629+0.02 then
    local key=tostring(b.id)
    if not candidate[key] then candidate[key]={frame=frame.frame,body=body(b)};firstCross=firstCross or candidate[key] end
   end
   if b.x+b.radius<2.712608 or b.x-b.radius>15.079759 or b.y+b.radius < -12.307442 or b.y-b.radius>2.884963 or math.abs(b.velX)>100 or math.abs(b.velY)>100 then outside=true end
  end end
  if outside and not remaining then remaining=30;artifact.firstOuterFrame=frame.frame;LeanTween.delayedCall(2,flush) end
  if remaining then remaining=remaining-1;if remaining==0 then flush() end end
  return table.unpack(returned,1,returned.n)
 end
 _G.codexSecondPhysicsMonitor={world=world,original=original,artifact=artifact,flush=flush,status=function()return n,captured end}
 u.log('MINI_SECOND_FAILURE_MONITOR armed=true allBodiesAndWarmContacts=true noStepValuesChanged=true world='..#codexGuardAudit..' revision='..result.store.revision())
end
