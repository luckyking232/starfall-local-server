return function(result,u)
 assert(not codexMini1Observer)
 local pb=require('pb');local base=CS.UnityEngine.Application.persistentDataPath
 local original,dispatch=Net.Send,Net.LuaMsgDispatcher;assert(debug.getinfo(original).source=='OfflineBootstrap')
 local entries
 for i=1,debug.getinfo(original).nups do local n,v=debug.getupvalue(original,i);if n=='historicalEntries' then entries=v end end
 assert(entries and #entries==2)
 local function raw()local f=assert(io.open(base..'/StarfallOffline/historical-mini1-research/profile.json','r'));local s=f:read('a');f:close();return s end
 local names={ActivityGetMiniGameReq=true,ActivityPlayMiniGameReq=true,ActivityRewardMiniGameReq=true,ActivityStageTaskRewardReq=true}
 local actions={ActivityPlayMiniGameReq='play',ActivityRewardMiniGameReq='daily',ActivityStageTaskRewardReq='task'}
 local o={original=original,dispatcher=dispatch,records={},responses={},baseline=result.store.load(),entries=entries};codexMini1Observer=o
 Net.LuaMsgDispatcher=function(cmd,packet,...)
  local name=Proto.MsgNameByID[cmd]
  if name and names[name:gsub('Rsp$','Req')] then
   local m=pb.decode('Msg',packet);local body=pb.decode(name,m.body or '')
   o.responses[m.head.sequence]={name=name,retCode=m.head.retCode,body=body}
   u.log('MINI1_NATIVE_RSP name='..name..' sequence='..m.head.sequence..' retCode='..m.head.retCode..' bodyBytes='..#(m.body or '')..' daily='..tostring(body.miniDailyNum)..' score='..tostring(body.miniScore)..' records='..tostring(body.records and #body.records))
  end
  return dispatch(cmd,packet,...)
 end
 Net.Send=function(name,msg,...)
  if not names[name] then return original(name,msg,...) end
  local context;for _,entry in ipairs(entries) do context=entry.capture(name,msg);if context then break end end
  if not context then u.log('MINI1_UNSCOPED name='..name);return original(name,msg,...) end
  assert(context.scope.info.baseInfo.activityId==70060501,'unexpected other mode while mini1 observing')
  local before=raw();local rev=result.store.revision();local returned=original(name,msg,...)
  local request=pb.decode('Msg',result.lastRequest);assert(request.head.cmd==Proto.MsgIdByName[name])
  local decoded=pb.decode(name,request.body);local seq=request.head.sequence;local after=raw()
  local r={name=name,msg=decoded,head={sequence=seq},session=result.transactionSession};o.records[#o.records+1]=r
  if context.round then local c=context.round;r.round={id=c.id,point=c.point,seconds=c.seconds,finished=c.finished,counts=c.counts,dayMarker=c.dayMarker} end
  local key=actions[name] and ('historicalMiniGame:70060501:70441001:'..actions[name]..':'..result.transactionSession..':'..seq)
  local receipt=key and result.store.load().processed_transactions[key]
  if receipt then
   local replay=context.mini.handlers[name](decoded,{sequence=seq},context)
   assert(u.eq(replay,receipt.result.response) and raw()==after,'mini1 replay wrote profile or changed original response');r.key=key
  elseif not actions[name] then assert(before==after,'mini1 read changed profile') end
  local f=assert(io.open(base..'/native-mini1-'..name..'-'..seq..'.pb','wb'));f:write(request.body);f:close()
  u.log('MINI1_NATIVE_REQ name='..name..' sequence='..seq..' request='..Json.encode(decoded)..' beforeRev='..rev..' afterRev='..result.store.revision()..' changed='..tostring(before~=after)..' realReceipt='..tostring(receipt~=nil)..' immediateReplayZeroWrite='..tostring(receipt~=nil)..' round='..(r.round and Json.encode(r.round) or 'none'))
  return returned
 end
 local p=result.store.load();assert(not p.historicalMiniGames)
 u.log('MINI1_NATIVE_BASELINE version=e1830f6 revision='..result.store.revision()..' flowerToken='..u.count(p,21001001)..' wheat='..u.count(p,21001002)..' material='..u.count(p,21010102)..' opal='..u.count(p,21000001)..' noHistory=true')
end
