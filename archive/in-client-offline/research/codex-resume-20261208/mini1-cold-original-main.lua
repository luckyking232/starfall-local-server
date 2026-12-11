return function(result,u)
 local w=assert(package.loaded.ActivityMiniGameMainWindow)
 local function find(fn,key,depth,seen)
  seen=seen or {};if seen[fn] or depth<=0 then return end;seen[fn]=true
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if type(v)=='function' then local r=find(v,key,depth-1,seen);if r then return r end end end
 end
 local ui=assert(find(w.InitBtn,'uis',4));assert(tostring(ui.Main.Top.Integral.NumberTxt.text)=='780' and ui.Main.Top.TodayIntegral.NumberTxt.text=='780/2000')
 assert(ui.Main.Botton.TodayTask.c1Ctr.selectedIndex==2 and ActorData.GetItemCount(21001001)==400 and ActorData.GetItemCount(21010102)==158)
 u.log('MINI1_COLD_ORIGINAL_MAIN totalScoreText780=true dailyText780/2000=true dailyRewardController2=true flowerToken=400 material=158 revision='..result.store.revision())
end
