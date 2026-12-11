return function(result,u)
 local a=FloatTipsUtil;local function read(fn,key)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end end
 local before=result.store.load();local rev=result.store.revision();local reqs=#codexMusicObserver.records
 local function sample(left)
  local layer=read(a.AddAndPlayTips,'popupLayer')
  if layer then for i=0,layer.numChildren-1 do
   local root=layer:GetChildAt(i);local com=root.asCom;local tip=com and com:GetChild('FloatTips');local word=tip and tip.asCom and tip.asCom:GetChild('WordTxt')
   if word and word.text:find('待核对',1,true) and root.alpha>.9 then
    assert(word.width<=tip.width and word.height<=tip.height)
    assert(u.eq(before,result.store.load()) and rev==result.store.revision())
    u.log('MUSIC_NATIVE_DEFERRED text='..word.text..' width='..word.width..' parentWidth='..tip.width..' height='..word.height..' parentHeight='..tip.height..' revision='..rev..' requests='..(#codexMusicObserver.records-reqs)..' wholeProfileEqual=true')
    return
   end
  end end
  if left>1 then LeanTween.delayedCall(.1,function()sample(left-1)end) else u.log('MUSIC_NATIVE_DEFERRED reasonNotObserved=true') end
 end
 sample(180)
end
