return function(result,u)
 local a=assert(codexMini1Lifecycle)
 for name,row in pairs(a) do
  row.seenOpen=UIMgr:IsWindowInList(WinResConfig[name].name);row.closeSeen=false;row.absentSeen=false
  local fn=row.window.OnClose
  for i=1,debug.getinfo(fn).nups do
   local key,old=debug.getupvalue(fn,i)
   if key=='state' then
    row.stateIndex=i;row.stateOriginal=old;row.closeWrapper=fn
    debug.setupvalue(fn,i,function(phase)
     if phase=='beforeLuaOnClose' then row.closeSeen=true;row.closeFrame=CS.UnityEngine.Time.frameCount end
     return old(phase)
    end)
   end
  end
  assert(row.stateIndex)
 end
 local function watch()
  local finished=0
  for name,row in pairs(a) do
   if UIMgr:IsWindowInList(WinResConfig[name].name) then row.seenOpen=true
   elseif row.seenOpen and not row.absentSeen then
    row.absentSeen=true
    u.log('MINI1_NATIVE_NAME_REMOVAL window='..name..' firstObservableAbsentFrame='..CS.UnityEngine.Time.frameCount..' luaOnCloseAlreadyDelivered='..tostring(row.closeSeen)..' luaCloseFrame='..tostring(row.closeFrame)..' noVisibleGapBeforeOnClose='..tostring(row.closeSeen))
   end
   if row.absentSeen then finished=finished+1 end
  end
  if finished==2 then UpdateManager.RemoveUpdateHandler(watch);u.log('MINI1_NATIVE_CLOSE_ORDER_CALIBRATION finishedBothWindowClasses=true') end
 end
 a.watch=watch;UpdateManager.AddUpdateHandler(watch)
 u.log('MINI1_NATIVE_CLOSE_ORDER_WATCH armedBeforeSubmitCloseAndNextCountdown=true noWindowCallsOrTimingChanged=true')
end
