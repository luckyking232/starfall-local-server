return function(result,u)
 local w=assert(package.loaded.ActivityMiniGameTaskWindow)
 local function find(fn,key,depth,seen)
  seen=seen or {};if seen[fn] or depth<=0 then return end;seen[fn]=true
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if type(v)=='function' then local x=find(v,key,depth-1,seen);if x then return x end end end
 end
 local ui=assert(find(w.InitBtn,'uis',4));local list=ui.Main.TipsList
 u.log('MINI1_TASK_LIST numItems='..list.numItems..' nativeChildren='..list.numChildren..' dailyText='..ui.Main.Integral.NumberTxt.text)
 for i=0,list.numChildren-1 do
  local g=list:GetChildAt(i);local t=g:GetChild('Tips');local b=t:GetChild('GetBtn')
  local p=b:LocalToGlobal(Vector2.zero);local q=b:LocalToGlobal(Vector2(b.width,b.height))
  u.log('MINI1_TASK_ROW index='..i..' title='..t:GetChild('WordTxt').text..' progress='..t:GetChild('NumberTxt').text..' status='..t:GetController('c1').selectedIndex..' x='..p.x..' y='..p.y..' x2='..q.x..' y2='..q.y)
 end
end
