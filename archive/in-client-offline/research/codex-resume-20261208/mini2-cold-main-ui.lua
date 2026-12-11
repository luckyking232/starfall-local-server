return function(result,u)
 local w=assert(package.loaded.Activity2MiniGameMainWindow)
 local function find(fn,key,depth)
  if depth<=0 then return end
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if type(v)=='function' then local r=find(v,key,depth-1);if r then return r end end end
 end
 local ui=assert(find(w.InitBtn,'uis',3));assert(tostring(ui.Main.Top.Integral.NumberTxt.text)=='1237')
 assert(ui.Main.Botton.TodayTask.c1Ctr.selectedIndex==2)
 assert(ActorData.GetItemCount(21001002)==700 and ActorData.GetItemCount(21010102)==168)
 u.log('MINI_COLD_ORIGINAL_MAIN highScoreText=1237 dailyRewardController=2 claimed=true wheatCache=700 materialCache=168 revision='..result.store.revision())
end
