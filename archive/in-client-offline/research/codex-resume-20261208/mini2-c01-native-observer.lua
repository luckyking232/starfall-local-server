return function(result,u)
 assert(not _G.codexMiniObserver)
 local pb=require('pb');local base=CS.UnityEngine.Application.persistentDataPath
 local original=Net.Send;local dispatch=Net.LuaMsgDispatcher
 assert(debug.getinfo(original).source=='OfflineBootstrap')
 local ui,mini
 for i=1,debug.getinfo(original).nups do local n,v=debug.getupvalue(original,i);if n=='historyUI' then ui=v end end
 assert(ui,'missing original scoped sender')
 mini=require('OfflineHistoricalMini2').new(result.store,result.transactionSession,'historical-mini2-research',os.time)
 local function raw() local f=assert(io.open(base..'/StarfallOffline/historical-mini2-research/profile.json','r'));local t=f:read('a');f:close();return t end
 local names={ActivityGetMiniGameReq=true,ActivityPlayMiniGameReq=true,ActivityRewardMiniGameReq=true,ActivityStageTaskRewardReq=true}
 local actions={ActivityPlayMiniGameReq='play',ActivityRewardMiniGameReq='daily',ActivityStageTaskRewardReq='task'}
 local observer={original=original,dispatcher=dispatch,records={},responses={},baseline=result.store.load()}
 _G.codexMiniObserver=observer
 Net.LuaMsgDispatcher=function(cmd,packet,...)
  local name=Proto.MsgNameByID[cmd]
  if name and names[name:gsub('Rsp$','Req')] then
   local m=pb.decode('Msg',packet);local body=pb.decode(name,m.body or '')
   observer.responses[m.head.sequence]={name=name,retCode=m.head.retCode,body=body}
   u.log('MINI_NATIVE_RSP name='..name..' sequence='..m.head.sequence..' retCode='..m.head.retCode..' bytes='..#packet..' daily='..tostring(body.miniDailyNum)..' score='..tostring(body.miniScore)..' records='..(body.records and #body.records or 0))
  end
  return dispatch(cmd,packet,...)
 end
 Net.Send=function(name,msg,...)
  if not names[name] then return original(name,msg,...) end
  local context=ui.capture(name,msg)
  if not context then u.log('MINI_UNSCOPED name='..name);return original(name,msg,...) end
  local before=raw();local rev=result.store.revision();local returned=original(name,msg,...)
  local request=pb.decode('Msg',result.lastRequest);assert(request.head.cmd==Proto.MsgIdByName[name])
  local decoded=pb.decode(name,request.body);local seq=request.head.sequence;local after=raw()
  local entry={name=name,msg=decoded,head={sequence=seq},session=result.transactionSession}
  observer.records[#observer.records+1]=entry
  if context.round then entry.round={id=context.round.id,point=context.round.point,seconds=context.round.seconds,finished=context.round.finished} end
  local key=actions[name] and ('historicalMiniGame:70060502:70441002:'..actions[name]..':'..result.transactionSession..':'..seq)
  local receipt=key and result.store.load().processed_transactions[key]
  if receipt then
   local replay=mini.handlers[name](decoded,{sequence=seq},context)
   assert(u.eq(replay,receipt.result.response) and raw()==after,'native mini receipt replay changed result or file')
   entry.key=key
  elseif not actions[name] then assert(before==after,'read wrote profile') end
  local f=assert(io.open(base..'/native-mini2-'..name..'-'..seq..'.pb','wb'));f:write(request.body);f:close()
  u.log('MINI_NATIVE_REQ name='..name..' sequence='..seq..' request='..Json.encode(decoded)..' beforeRev='..rev..' afterRev='..result.store.revision()..' changed='..tostring(before~=after)..' realReceipt='..tostring(receipt~=nil)..' immediateReplayZeroWrite='..tostring(receipt~=nil)..' round='..(entry.round and Json.encode(entry.round) or 'none'))
  return returned
 end
 local p=result.store.load()
 u.log('MINI_BASELINE version=c01f0e7 revision='..result.store.revision()..' wheat='..u.count(p,21001002)..' material='..u.count(p,21010102)..' opal='..u.count(p,21000001)..' noHistoricalLedger='..tostring(p.historicalMiniGames==nil))
end
