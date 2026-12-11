return function(result,u)
 for i,s in ipairs(codexGuardAudit) do
  local out={}
  for _,b in ipairs(s.world.bodies) do
   out[#out+1]={id=b.id,kind=b.bodyType,x=b.x,y=b.y,vx=b.velX,vy=b.velY,aabb=b.aabb,radius=b.radius,remove=b._to_remove_}
  end
  u.log('GUARD_WORLD_BODIES world='..i..' '..Json.encode(out))
 end
 local c=package.loaded.Activity2_MiniGameController
 local function up(fn,k)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==k then return v end end end
 local create=up(c.CreateReadyFruit,'CreateFruit');local fruits=up(create,'fruits')
 local a={};for _,f in ipairs(fruits or {}) do local p=f.transform.localPosition;a[#a+1]={level=f.level,x=p.x,y=p.y} end
 u.log('GUARD_ORIGINAL_FRUITS '..Json.encode(a))
end
