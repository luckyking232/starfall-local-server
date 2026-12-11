return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath;local pb=require('pb')
 local function raw() local f=assert(io.open(base..'/StarfallOffline/historical-mini2-research/profile.json','r'));local s=f:read('a');f:close();return s end
 local before=raw();local rev=result.store.revision();local oldSend=Net.Send;local oldDispatch=Net.LuaMsgDispatcher
 assert(debug.getinfo(oldSend).source=='OfflineBootstrap')
 local responseSeen=false;local reasonSeen=false
 Net.LuaMsgDispatcher=function(cmd,packet,...)
  if cmd~=Proto.MsgIdByName.GetExpeditionInfoReq+100000 then return oldDispatch(cmd,packet,...) end
  Net.LuaMsgDispatcher=oldDispatch
  local response=pb.decode('Msg',packet);assert(response.head.retCode==-1000)
  responseSeen=true;local returned=oldDispatch(cmd,packet,...)
  u.log('EXP_318_NATIVE_RESPONSE retCode=-1000 sequence='..response.head.sequence..' bytes='..#packet..' originalDispatcherRan=true')
  return returned
 end
 Net.Send=function(name,msg,...)
  if name~='GetExpeditionInfoReq' then return oldSend(name,msg,...) end
  Net.Send=oldSend
  u.log('EXP_318_OWNER open='..tostring(UIMgr:IsWindowOpen(WinResConfig.ExpeditionWindow.name))..' top='..tostring(UIMgr:GetTopWindow())..' bridge='..tostring(UIMgr:GetWindow(WinResConfig.ExpeditionWindow.name)~=nil))
  return oldSend(name,msg,...)
 end
 local function measure(left)
  local layer
  for i=1,debug.getinfo(FloatTipsUtil.AddAndPlayTips).nups do local n,v=debug.getupvalue(FloatTipsUtil.AddAndPlayTips,i);if n=='popupLayer' then layer=v end end
  if layer then for i=0,layer.numChildren-1 do local root=layer:GetChildAt(i);local com=root.asCom;local tip=com and com:GetChild('FloatTips');local word=tip and tip.asCom and tip.asCom:GetChild('WordTxt')
   if word and word.text=='原远征章关和轮换待核对' and root.alpha>.9 then assert(word.width<=tip.width);reasonSeen=true;u.log('EXP_318_REASON width='..word.width..' parentWidth='..tip.width..' text='..word.text);return end
  end end
  assert(left>1,'expedition reason was not observed');LeanTween.delayedCall(.1,function()measure(left-1)end)
 end
 ld('Expedition',function() OpenWindow(WinResConfig.ExpeditionWindow.name) end)
 LeanTween.delayedCall(.05,function()measure(35)end)
 LeanTween.delayedCall(2,function()
  assert(responseSeen and reasonSeen)
  assert(not UIMgr:IsWindowOpen(WinResConfig.ExpeditionWindow.name) and not UIMgr:IsWindowInList(WinResConfig.ExpeditionWindow.name))
  assert(UIMgr:IsWindowOpen(WinResConfig.HomeWindow.name) and UIMgr:GetTopWindow()==WinResConfig.HomeWindow.name)
  assert(raw()==before and rev==result.store.revision())
  assert(Net.Send==oldSend and Net.LuaMsgDispatcher==oldDispatch)
  u.log('EXP_318_AUTOMATIC_RETURN status=OK originalWindowClosed=true originalHomeRestored=true profileBytesUnchanged=true revision='..rev..' originalNetAndDispatcherRestored=true controlledOriginalWindow=true noFakeInfo=true')
 end)
end
