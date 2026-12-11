return function(result,u)
 local old=assert(codexMiniThird);local f=assert(io.open(CS.UnityEngine.Application.persistentDataPath..'/StarfallOffline/historical-mini2-research/profile.json','r'));assert(f:read('a')==old.raw);f:close()
 assert(old.rev==result.store.revision() and old.requests==#codexMiniObserver.records and old.worlds==#codexGuardAudit)
 local layer
 for i=1,debug.getinfo(FloatTipsUtil.AddAndPlayTips).nups do local n,v=debug.getupvalue(FloatTipsUtil.AddAndPlayTips,i);if n=='popupLayer' then layer=v end end
 local function sample(left)
  if layer then for i=0,layer.numChildren-1 do
   local root=layer:GetChildAt(i);local com=root.asCom;local tip=com and com:GetChild('FloatTips');local word=tip and tip.asCom and tip.asCom:GetChild('WordTxt')
   if word and word.text=='已完成两次，后续规则待核对' and root.alpha>.9 then
    assert(UIMgr:GetTopWindow()==WinResConfig.Activity2MiniGameMainWindow.name and not UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameWindow.name))
    assert(word.width<=tip.width and word.height<=tip.height)
    u.log('MINI_THIRD_START_DEFERRED wholeProfileBytesUnchanged=true noRPC=true noNewWorld=true originalMainRestored=true reason='..word.text..' width='..word.width..' parentWidth='..tip.width..' revision='..old.rev)
    return
   end
  end end
  assert(left>1,'third start reason not observed');LeanTween.delayedCall(.1,function()sample(left-1)end)
 end
 sample(30)
end
