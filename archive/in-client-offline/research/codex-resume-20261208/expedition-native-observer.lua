return function(result,u)
 assert(not _G.codexExpObserver)
 local pb=require('pb');local root=CS.UnityEngine.Application.persistentDataPath
 local function raw() local f=assert(io.open(root..'/StarfallOffline/card-collection-research/profile.json','r'));local t=f:read('a');f:close();return t end
 local names={GetExpeditionInfoReq=true,GetExpeditionRewardReq=true,GetStagePrepareInfoReq=true,PrepareBattleReq=true,ChallengeStageReq=true}
 local oldSend=Net.Send;local oldDispatch=Net.LuaMsgDispatcher
 assert(debug.getinfo(oldSend).source=='OfflineBootstrap')
 local observer={originalSend=oldSend,originalDispatch=oldDispatch,records={},responses={},raw=raw,baseline=raw(),revision=result.store.revision()}
 _G.codexExpObserver=observer
 Net.LuaMsgDispatcher=function(cmd,packet,...)
  local name=Proto.MsgNameByID[cmd]
  if name and names[name:gsub('Rsp$','Req')] then
   local msg=pb.decode('Msg',packet)
   assert(msg.head.retCode==-1000,'unexpected expedition success')
   observer.responses[msg.head.sequence]=name
   u.log('NATIVE_EXP_RSP name='..name..' sequence='..msg.head.sequence..' retCode='..msg.head.retCode..' bytes='..#packet)
  end
  return oldDispatch(cmd,packet,...)
 end
 Net.Send=function(name,msg,...)
  if not names[name] then return oldSend(name,msg,...) end
  local before=raw();local rev=result.store.revision();local v=oldSend(name,msg,...)
  local request=pb.decode('Msg',result.lastRequest)
  assert(request.head.cmd==Proto.MsgIdByName[name])
  assert(raw()==before and result.store.revision()==rev,'expedition sync wrote')
  local rec={name=name,sequence=request.head.sequence};observer.records[#observer.records+1]=rec
  local f=assert(io.open(root..'/native-exp-'..name..'-'..rec.sequence..'.pb','wb'));f:write(request.body);f:close()
  LeanTween.delayedCall(.3,function()
   assert(raw()==before and result.store.revision()==rev,'expedition delivery wrote')
   u.log('NATIVE_EXP_REQ name='..name..' sequence='..rec.sequence..' profileBytesUnchanged=true revision='..rev)
  end)
  return v
 end
 ld('Expedition',function() OpenWindow(WinResConfig.ExpeditionWindow.name) end)
 u.log('NATIVE_EXP_WINDOW controlledOriginalWindowOpenRequested=true notNaturalExplorationEntry=true')
end
