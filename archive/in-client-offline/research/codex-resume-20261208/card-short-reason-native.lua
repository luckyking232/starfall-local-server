return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath
 local function raw() local f=assert(io.open(base..'/StarfallOffline/card-collection-research/profile.json','r'));local s=f:read('a');f:close();return s end
 local before=raw();local rev=result.store.revision()
 CardService.ActivateHandBookGrowReq(0)
 assert(raw()==before and rev==result.store.revision())
 local api=FloatTipsUtil;local layer
 local function sample(left)
  for i=1,debug.getinfo(api.AddAndPlayTips).nups do local n,v=debug.getupvalue(api.AddAndPlayTips,i);if n=='popupLayer' then layer=v end end
  if layer then for i=0,layer.numChildren-1 do
   local root=layer:GetChildAt(i);local com=root.asCom;local tip=com and com:GetChild('FloatTips');local word=tip and tip.asCom and tip.asCom:GetChild('WordTxt')
   if word and word.text=='图鉴全激活跨组及末尾待核对，暂挂' and root.alpha>.9 then
    assert(word.width<=tip.width and word.height<=tip.height and raw()==before and rev==result.store.revision())
    u.log('NATIVE_SHORT_CARD_REASON version=6345078 text='..word.text..' width='..word.width..' parentWidth='..tip.width..' height='..word.height..' parentHeight='..tip.height..' fullRPCBytesUnchanged=true controlledOriginalService=true')
    return
   end
  end end
  assert(left>1,'short reason not observed');LeanTween.delayedCall(.1,function()sample(left-1)end)
 end
 LeanTween.delayedCall(.05,function()sample(30)end)
end
