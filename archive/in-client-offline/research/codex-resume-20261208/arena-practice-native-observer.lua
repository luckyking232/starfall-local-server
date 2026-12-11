-- Research observer only. It records original wire traffic without invoking services.
return function(result,u)
 assert(not codexArenaPracticeObserver,'previous arena observer must be restored')
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap','expected bare approved transport')
 local base=CS.UnityEngine.Application.persistentDataPath
 local f=assert(io.open(base..'/StarfallOffline/profile-slot.txt','r'))
 local slot=f:read('a');f:close()
 assert(slot=='arena-practice-native','observer is restricted to its isolated research slot')
 assert(result.store.load().testFixture.localSimulation,'research fixture label required')
 local pb=require('pb')
 local function now()return CS.UnityEngine.Time.realtimeSinceStartup end
 local function hex(s)return (s:gsub('.',function(c)return string.format('%02x',string.byte(c))end)) end
 local watched={ArenaGetAllReq=true,ArenaGetMatchReq=true,ArenaGetOpponentFormationReq=true,
  GetStagePrepareInfoReq=true,SaveStagePrepareInfoReq=true,PrepareBattleReq=true,
  ChallengeStageReq=true,ArenaGetAllDefenseReq=true,ArenaSetDefenseReq=true,
  GetOtherCardInfoReq=true,ArenaGetTopRankReq=true,GetOtherDetailInfoReq=true,
  ArenaGetRecordReq=true,GetBattleRecordReq=true,ArenaResetFightNumReq=true,
  ArenaRefreshFightCDReq=true,ArenaGetRankRewardReq=true}
 local wantedRsp={}
 for name in pairs(watched)do wantedRsp[name:gsub('Req$','Rsp')]=true end
 local originalSend,originalDispatch,originalWaiter,originalWarn=Net.Send,Net.LuaMsgDispatcher,MsgWaiter,FloatTipsUtil.ShowWarnTips
 local o={slot=slot,session=result.transactionSession,startRevision=result.store.revision(),
  requests={},responses={},warnings={},frameSamples={},sendDepth=0,finished=false}
 codexArenaPracticeObserver=o
 local function save()
  local out=assert(io.open(base..'/offline_arena_practice_wire.json','w'))
  out:write(Json.encode({slot=o.slot,session=o.session,startRevision=o.startRevision,
   requests=o.requests,responses=o.responses,warnings=o.warnings,frameSamples=o.frameSamples,finished=o.finished}))
  out:close()
 end
 local function snapshot(which)
  if not o.captureTag then return end
  assert(o.captureTag=='win' or o.captureTag=='lose' or o.captureTag=='defense')
  local src=assert(io.open(base..'/StarfallOffline/'..slot..'/profile.json','rb'))
  local bytes=src:read('a');src:close()
  local dst=assert(io.open(base..'/offline_arena_practice_'..o.captureTag..'_'..which..'.json','wb'))
  dst:write(bytes);dst:close()
 end
 function o.start_frames(label)
  assert(not o.frameWatch,'finish the previous sample first')
  local sample={label=label,frames=0,maxGapSeconds=0,over50ms=0,over100ms=0}
  local previous=now();o.frameSamples[#o.frameSamples+1]=sample
  o.frameWatch=function()
   local t=now();local gap=t-previous;previous=t
   sample.frames=sample.frames+1;sample.maxGapSeconds=math.max(sample.maxGapSeconds,gap)
   if gap>.05 then sample.over50ms=sample.over50ms+1 end
   if gap>.1 then sample.over100ms=sample.over100ms+1 end
  end
  UpdateManager.AddUpdateHandler(o.frameWatch)
 end
 function o.stop_frames()
  if o.frameWatch then UpdateManager.RemoveUpdateHandler(o.frameWatch);o.frameWatch=nil;save()end
 end
 MsgWaiter=function(waitName,sendName,timeout,sequence,...)
  if watched[sendName]then
   local packet=assert(result.lastRequest,'original request bytes missing before waiter')
   local msg=assert(pb.decode('Msg',packet))
   assert(msg.head.sequence==sequence and msg.head.cmd==Proto.MsgIdByName[sendName],
    'waiter/request identity differs; stop observer before drawing conclusions')
   local entry={name=sendName,sequence=sequence,at=now(),revision=result.store.revision(),
    bodyHex=hex(msg.body or ''),sendDepth=o.sendDepth}
   o.requests[#o.requests+1]=entry
   if sendName=='PrepareBattleReq' or sendName=='ArenaSetDefenseReq'then snapshot('before')end
   u.log('ARENA_PRACTICE_NATIVE_REQ name='..sendName..' sequence='..sequence..
    ' revision='..entry.revision..' bodyBytes='..#(msg.body or '')..' sendDepth='..o.sendDepth)
   if sendName=='PrepareBattleReq' or sendName=='ChallengeStageReq'then save()end
  end
  return originalWaiter(waitName,sendName,timeout,sequence,...)
 end
 Net.Send=function(name,msg,...)
  o.sendDepth=o.sendDepth+1
  local args=table.pack(...)
  local out=table.pack(xpcall(function()return originalSend(name,msg,table.unpack(args,1,args.n))end,debug.traceback))
  o.sendDepth=o.sendDepth-1
  if not out[1]then error(out[2],0)end
  return table.unpack(out,2,out.n)
 end
 Net.LuaMsgDispatcher=function(command,packet,...)
  local name=Proto.MsgNameByID[command]
  if wantedRsp[name]then
   local msg=assert(pb.decode('Msg',packet))
   local entry={name=name,sequence=msg.head.sequence,retCode=msg.head.retCode,at=now(),
    revision=result.store.revision(),bodyHex=hex(msg.body or ''),top=tostring(UIMgr:GetTopWindow())}
   o.responses[#o.responses+1]=entry
   if name=='ChallengeStageRsp' or name=='ArenaSetDefenseRsp'then snapshot('after')end
   u.log('ARENA_PRACTICE_NATIVE_RSP name='..name..' sequence='..entry.sequence..
    ' retCode='..entry.retCode..' revision='..entry.revision..' bodyBytes='..#(msg.body or '')..' top='..entry.top)
   save()
  end
  return originalDispatch(command,packet,...)
 end
 FloatTipsUtil.ShowWarnTips=function(text,...)
  o.warnings[#o.warnings+1]={at=now(),text=tostring(text),top=tostring(UIMgr:GetTopWindow()),revision=result.store.revision()}
  u.log('ARENA_PRACTICE_NATIVE_WARN text='..tostring(text))
  save()
  return originalWarn(text,...)
 end
 function o.save()save()end
 function o.finish()
  assert(not o.finished)
  o.stop_frames()
  Net.Send,Net.LuaMsgDispatcher,MsgWaiter,FloatTipsUtil.ShowWarnTips=originalSend,originalDispatch,originalWaiter,originalWarn
  o.finished=true;save()
  assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
  u.log('ARENA_PRACTICE_OBSERVER_RESTORED requests='..#o.requests..' responses='..#o.responses..
   ' revision='..result.store.revision()..' top='..tostring(UIMgr:GetTopWindow()))
 end
 save()
 u.log('ARENA_PRACTICE_OBSERVER_ARMED session='..o.session..' revision='..o.startRevision..' noServiceInvoked=true')
end
