return function(result,u)
 local c=assert(package.loaded.Activity2_MiniGameController)
 local function up(fn,key)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end end
 local create=assert(up(c.CreateReadyFruit,'CreateFruit'));local fruits=assert(up(create,'fruits'))
 local out={}
 for i,f in ipairs(fruits) do local p=f.transform.localPosition;out[#out+1]=string.format('%d:L%s(%.3f,%.3f)',i,tostring(f.level),p.x,p.y) end
 u.log('MINI_PHYSICAL_OBJECTS count='..#fruits..' '..table.concat(out,' ')..' controllerPause='..tostring(up(c.Pause,'pause'))..' revision='..result.store.revision()..' readonly=true')
end
