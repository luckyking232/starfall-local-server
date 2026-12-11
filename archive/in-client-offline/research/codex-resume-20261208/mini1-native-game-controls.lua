return function(result,u)
 local w=assert(package.loaded.ActivityMiniGameWindow)
 local function find(fn,key,depth,seen)
  seen=seen or {};if seen[fn] or depth<=0 then return end;seen[fn]=true
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if type(v)=='function' then local a=find(v,key,depth-1,seen);if a then return a end end end
 end
 local ui=assert(find(w.InitBtn,'uis',4));local points={}
 local function rect(name,b)
  local p=b:LocalToGlobal(Vector2.zero);local q=b:LocalToGlobal(Vector2(b.width,b.height))
  u.log('MINI1_NATIVE_CONTROL name='..name..' x='..p.x..' y='..p.y..' x2='..q.x..' y2='..q.y)
  return {x=(p.x+q.x)/2,y=(p.y+q.y)/2}
 end
 rect('PauseBtn',ui.Main.PauseBtn);rect('CloseBtn',ui.Main.CloseBtn)
 for i=1,9 do points[i]=rect('Dot'..i,ui.Main.FlowerMap['Dot'..i..'Btn']) end
 local f=assert(io.open(CS.UnityEngine.Application.persistentDataPath..'/offline_mini1_native_controls.json','w'));f:write(Json.encode(points));f:close()
 u.log('MINI1_NATIVE_GAME top='..tostring(UIMgr:GetTopWindow())..' originalElapsed='..Activity1_MiniGameController.GetElapseTime()..' isPaused='..tostring(Activity1_MiniGameController.IsPaused())..' revision='..result.store.revision())
end
