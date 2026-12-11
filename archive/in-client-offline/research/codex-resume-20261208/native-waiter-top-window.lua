return function(result,u)
 local waiter=require('MsgWaiter');local sequence=4000000101
 local before=UIMgr:GetTopWindow();local rev=result.store.revision()
 assert(waiter.sequenceMap[sequence]==nil)
 MsgWaiter('GetExpeditionInfoRsp','GetExpeditionInfoReq',function()error('diagnostic waiter must be removed before timeout')end,sequence)
 LeanTween.delayedCall(.35,function()
  local top=UIMgr:GetTopWindow();local net=WinResConfig.NetCheckWindow.name
  u.log('NATIVE_WAITER_TOP before='..tostring(before)..' during='..tostring(top)..' NetCheckOpen='..tostring(UIMgr:IsWindowOpen(net))..' NetCheckName='..tostring(net)..' pending='..#waiter.waitMsgTable..' diagnosticOnlyNoRPC=true')
  waiter.ReceiveMsg(Proto.MsgIdByName.GetExpeditionInfoReq+100000,sequence,0)
  LeanTween.delayedCall(.3,function()
   assert(result.store.revision()==rev)
   u.log('NATIVE_WAITER_REMOVED after='..tostring(UIMgr:GetTopWindow())..' NetCheckOpen='..tostring(UIMgr:IsWindowOpen(net))..' pending='..#waiter.waitMsgTable..' revisionUnchanged=true')
  end)
 end)
end
