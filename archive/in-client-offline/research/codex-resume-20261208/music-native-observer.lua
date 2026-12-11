return function(result,u)
 assert(not _G.codexMusicObserver)
 local pb=require('pb');local base=CS.UnityEngine.Application.persistentDataPath
 local original=Net.Send;local dispatch=Net.LuaMsgDispatcher
 assert(debug.getinfo(original).source=='OfflineBootstrap')
 local music=require('OfflineMusicPreferences').new(result.store,result.archive,result.transactionSession,'music-research')
 local function raw()local f=assert(io.open(base..'/StarfallOffline/music-research/profile.json','r'));local s=f:read('a');f:close();return s end
 local names={GetStoryListReq=true,OperateStarSoundReq=true,OperateSoundPlayListReq=true}
 local observer={original=original,dispatcher=dispatch,records={},responses={},baseline=result.store.load()}
 _G.codexMusicObserver=observer
 Net.LuaMsgDispatcher=function(cmd,packet,...)
  local name=Proto.MsgNameByID[cmd]
  if name and names[name:gsub('Rsp$','Req')] then
   local m=pb.decode('Msg',packet);local d=pb.decode(name,m.body or '')
   observer.responses[m.head.sequence]={retCode=m.head.retCode,body=d}
   u.log('MUSIC_NATIVE_RSP name='..name..' sequence='..m.head.sequence..' retCode='..m.head.retCode..' bodyBytes='..#(m.body or '')..' story='..tostring(d.storyList and #d.storyList)..' stars='..tostring(d.staredSoundLst and #d.staredSoundLst)..' playlist='..tostring(d.soundPlaylist and #d.soundPlaylist))
  end
  return dispatch(cmd,packet,...)
 end
 Net.Send=function(name,msg,...)
  if not names[name] then return original(name,msg,...) end
  local before=raw();local rev=result.store.revision();local returned=original(name,msg,...)
  local request=pb.decode('Msg',result.lastRequest);assert(request.head.cmd==Proto.MsgIdByName[name])
  local decoded=pb.decode(name,request.body);local seq=request.head.sequence;local after=raw()
  local row={name=name,msg=decoded,head={sequence=seq},session=result.transactionSession}
  observer.records[#observer.records+1]=row
  if name~='GetStoryListReq' then
   row.key='music:'..name..':music-research:'..result.transactionSession..':'..seq
   local replay=music.handlers[name](decoded,{sequence=seq})
   assert(raw()==after,'music replay wrote profile')
   local receipt=result.store.load().processed_transactions[row.key]
   if receipt then assert(u.eq(replay,receipt.result),'music receipt differs') end
  else assert(before==after,'music read send wrote profile') end
  local f=assert(io.open(base..'/native-music-'..name..'-'..seq..'.pb','wb'));f:write(request.body);f:close()
  u.log('MUSIC_NATIVE_REQ name='..name..' sequence='..seq..' request='..Json.encode(decoded)..' beforeRev='..rev..' afterRev='..result.store.revision()..' changed='..tostring(before~=after)..' directReplayZeroWrite='..tostring(name~='GetStoryListReq'))
  return returned
 end
 local p=result.store.load();local d=p.storyData or {}
 u.log('MUSIC_BASELINE revision='..result.store.revision()..' story='..#(d.storyList or {})..' stars='..#(d.staredSoundLst or {})..' playlist='..#(d.soundPlaylist or {})..' opal='..u.count(p,21000001)..' energy='..u.count(p,21000004))
end
