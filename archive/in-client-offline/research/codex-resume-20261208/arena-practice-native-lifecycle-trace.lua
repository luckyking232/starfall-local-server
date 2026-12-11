return function(result,u)
 assert(not codexArenaLifecycleTrace)
 local ui
 for i=1,debug.getinfo(result.installArenaUI).nups do local n,v=debug.getupvalue(result.installArenaUI,i);if n=='arenaUI'then ui=v end end
 assert(ui)
 local trace={old={},ui=ui};codexArenaLifecycleTrace=trace
 local function state()
  local values={};local context=ui.scope()
  for _,name in ipairs({'ArenaWindow','FormationWindow','FormationCardTipsWindow','ArenaRankWindow','ArenaRecordWindow'})do
   local conf=WinResConfig[name]
   local ok,bridge=pcall(UIMgr.GetWindow,UIMgr,conf.name)
   local ih,hidden=pcall(UIMgr.IsWindowHide,UIMgr,conf.name)
   local il,inList=pcall(UIMgr.IsWindowInList,UIMgr,conf.name)
   values[#values+1]=name..'['..tostring(UIMgr:IsWindowOpen(conf.name))..'/'..
    (ih and tostring(hidden)or'?')..'/'..(il and tostring(inList)or'?')..'/bridge='..tostring(ok and bridge~=nil)..']'
  end
  return 'scope='..tostring(context and context.id)..' '..table.concat(values,',')
 end
 for _,name in ipairs({'enter','leave','leave_formation','select','confirm'})do
  local original=ui[name];trace.old[name]=original
  ui[name]=function(...)
   u.log('ARENA_LIFECYCLE_BEFORE method='..name..' '..state()..' stack='..debug.traceback('',2))
   local out=table.pack(original(...))
   u.log('ARENA_LIFECYCLE_AFTER method='..name..' '..state())
   return table.unpack(out,1,out.n)
  end
 end
 function trace.restore()
  for name,original in pairs(trace.old)do ui[name]=original end
  u.log('ARENA_LIFECYCLE_TRACE_RESTORED '..state())
  codexArenaLifecycleTrace=nil
 end
 u.log('ARENA_LIFECYCLE_TRACE_ARMED flags=open/hidden/inList/bridge '..state())
end
