return function(result,u)
 local o=assert(codexMini1Calibration);local before,rev=o.raw(),result.store.revision()
 assert(Activity1_MiniGameController.IsPaused() and o.pausedAt and #o.requests==0)
 local function sample(left)
  local layer
  for i=1,debug.getinfo(FloatTipsUtil.AddAndPlayTips).nups do local n,v=debug.getupvalue(FloatTipsUtil.AddAndPlayTips,i);if n=='popupLayer' then layer=v end end
  if layer then for i=0,layer.numChildren-1 do
   local root=layer:GetChildAt(i);local com=root.asCom;local tip=com and com:GetChild('FloatTips');local word=tip and tip.asCom and tip.asCom:GetChild('WordTxt')
   if word and word.text=='退出结算待核对，未计入收获' and root.alpha>.9 then
    assert(word.width<=tip.width and word.height<=tip.height and o.raw()==before and rev==result.store.revision() and #o.requests==0)
    o.exitWarn=word.text
    u.log('MINI1_EXIT_DEFERRED_NATIVE text='..word.text..' width='..word.width..' parentWidth='..tip.width..' height='..word.height..' parentHeight='..tip.height..' transactionRequests=0 wholeProfileBytesUnchanged=true revision='..rev)
    return
   end
  end end
  if left>1 then LeanTween.delayedCall(.1,function()sample(left-1)end) else u.log('MINI1_EXIT_DEFERRED_NATIVE reasonNotObserved=true')end
 end
 sample(180)
end
