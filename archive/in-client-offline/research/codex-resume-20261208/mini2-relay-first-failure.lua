return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath
 local f=assert(io.open(base..'/mini2-first-physics-failure.json','r'));local s=f:read('a');f:close()
 assert(#s>1000 and s:sub(1,1)=='[')
 u.log('PHYSICS_RING_JSON '..s)
 u.log('PHYSICS_RING_RELAY bytes='..#s..' appReadOnly=true noRootUsed=true revision='..result.store.revision())
end
