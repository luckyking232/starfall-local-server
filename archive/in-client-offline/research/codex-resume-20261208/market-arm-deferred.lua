return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath
 local function raw()local f=assert(io.open(base..'/StarfallOffline/historical-mini2-research/profile.json','r'));local s=f:read('a');f:close();return s end
 local before,rev,reqs=raw(),result.store.revision(),#codexMarketObserver.records
 local function sample(left)
  local layer
  for i=1,debug.getinfo(FloatTipsUtil.AddAndPlayTips).nups do local n,v=debug.getupvalue(FloatTipsUtil.AddAndPlayTips,i);if n=='popupLayer' then layer=v end end
  if layer then for i=0,layer.numChildren-1 do
   local root=layer:GetChildAt(i);local com=root.asCom;local tip=com and com:GetChild('FloatTips');local word=tip and tip.asCom and tip.asCom:GetChild('WordTxt')
   if word and word.text:find('待核对',1,true) and root.alpha>.9 then
    assert(word.width<=tip.width and word.height<=tip.height)
    assert(before==raw() and rev==result.store.revision() and #codexMarketObserver.records==reqs+1)
    u.log('MARKET_NATIVE_DEFERRED text='..word.text..' width='..word.width..' parentWidth='..tip.width..' height='..word.height..' parentHeight='..tip.height..' revision='..rev..' grid='..codexMarketObserver.records[#codexMarketObserver.records].msg.gridId..' wholeProfileBytesUnchanged=true')
    return
   end
  end end
  if left>1 then LeanTween.delayedCall(.1,function()sample(left-1)end) else u.log('MARKET_NATIVE_DEFERRED reasonNotObserved=true') end
 end
 sample(180)
end
