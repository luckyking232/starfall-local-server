return function(result,u)
 assert(not _G.codexPhysicsMonitor)
 local c=assert(package.loaded.Activity2_MiniGameController)
 local function up(fn,key)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end end
 local world=assert(up(c.DropReadyFruit,'world'));local original=assert(world.step)
 local function vec(v) if type(v)=='table' then local t={};for i=1,math.min(#v,8) do t[i]=v[i] end;return t end end
 local function body(b)
  return {id=b.id,sn=b._sn,kind=b.bodyType,remove=b._to_remove_,sleeping=b.sleeping,trigger=b.isTrigger,
   x=b.x,y=b.y,vx=b.velX,vy=b.velY,va=b.velAng,lvx=b.lastVelX,lvy=b.lastVelY,last=vec(b.last),
   center=vec(b.center),aabb=vec(b.aabb),radius=b.radius}
 end
 local function bodies()
  local out={};for _,b in ipairs(world.bodies) do if b.bodyType==2 and not b._to_remove_ then out[#out+1]=body(b) end end;return out
 end
 local ring={};local count=0;local captured=false
 local function arbiters()
  local out={};local cm=world.collideManager
  for i=1,cm.arbiterCount do local a=cm.arbiters[i];local cs={}
   for _,v in ipairs(a.contacts) do cs[#cs+1]={depth=v.depth,ni=v.normalImpulse,ti=v.tangentImpulse,nm=v.normalMass,tm=v.tangentMass,vb=v.velocityBias,
    ca=vec(v.contactOnA),cb=vec(v.contactOnB),aa=vec(v.armA),ab=vec(v.armB)} end
   out[#out+1]={key=a.key,A=body(a.bodyA),B=body(a.bodyB),overlap=a.overlap,normal=vec(a.normal),tangent=vec(a.tangent),contacts=cs}
  end
  return out
 end
 world.step=function(self,dt,...)
  if captured then return original(self,dt,...) end
  count=count+1
  local entry={n=count,frame=CS.UnityEngine.Time.frameCount,dt=dt,nativeDelta=CS.UnityEngine.Time.deltaTime,scale=CS.UnityEngine.Time.timeScale,before=bodies()}
  local returned=table.pack(original(self,dt,...))
  entry.after=bodies();entry.arbiters=arbiters()
  ring[#ring+1]=entry;if #ring>60 then table.remove(ring,1) end
  local failed=false
  for _,b in ipairs(entry.after) do if b.x~=b.x or b.y~=b.y or math.abs(b.vx)>100 or math.abs(b.vy)>100 or math.abs(b.x)>50 or math.abs(b.y)>50 then failed=true end end
  if failed then
   captured=true
   local base=CS.UnityEngine.Application.persistentDataPath
   local f=assert(io.open(base..'/mini2-first-physics-failure.json','w'));f:write(Json.encode(ring));f:close()
   u.log('MINI_FIRST_FAILURE captured=true frame='..entry.frame..' dt='..dt..' frames='..#ring..' destination=mini2-first-physics-failure.json noPhysicsValuesChanged=true')
  end
  return table.unpack(returned,1,returned.n)
 end
 _G.codexPhysicsMonitor={world=world,original=original,ring=ring,status=function()return count,captured end}
 for _,b in ipairs(world.bodies) do if b.id and b.id<=5 then u.log('MINI_STATIC_BODY '..Json.encode({body=body(b),vertices=vec(b.vertices),normals=vec(b.normals)})) end end
 u.log('MINI_FIRST_FAILURE_MONITOR installed=true originalStepSource='..debug.getinfo(original).source..' revision='..result.store.revision()..' pause='..tostring(up(c.Pause,'pause')))
end
