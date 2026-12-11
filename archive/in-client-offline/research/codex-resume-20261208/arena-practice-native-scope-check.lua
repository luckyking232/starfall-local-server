return function(result,u)
 local ui
 for i=1,debug.getinfo(result.installArenaUI).nups do local n,v=debug.getupvalue(result.installArenaUI,i);if n=='arenaUI'then ui=v end end
 assert(ui,'expected installed UI object')
 local context=ui.scope()
 local names={}
 for _,name in ipairs({'ArenaWindow','FormationWindow','FormationCardTipsWindow','AdventureWindow','HomeWindow'})do
  names[#names+1]=name..':'..tostring(UIMgr:IsWindowOpen(WinResConfig[name].name))
 end
 local requests=assert(codexArenaPracticeObserver).requests;local last
 for i=#requests,1,-1 do if requests[i].name=='GetOtherCardInfoReq'then last=requests[i];break end end
 local msg
 if last then
  local raw=last.bodyHex:gsub('..',function(pair)return string.char(tonumber(pair,16))end)
  msg=require('pb').decode('GetOtherCardInfoReq',raw)
 end
 local fields={};for k,v in pairs(msg or {})do fields[#fields+1]=k..':'..tostring(v)end;table.sort(fields)
 local waiter=require('MsgWaiter');local pending=0
 for _,row in ipairs(waiter.waitMsgTable)do if last and row.sequence==last.sequence then pending=pending+1 end end
 u.log('ARENA_NATIVE_SCOPE_DIAG contextPresent='..tostring(context~=nil)..' view='..tostring(context and context.id)..
  ' windows='..table.concat(names,',')..' actual1414='..table.concat(fields,',')..
  ' itsWaiterPending='..pending..' revision='..result.store.revision()..' noStateChangedByDiagnostic=true')
end
