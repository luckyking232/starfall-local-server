return function(result,util)
 local api=_G.FloatTipsUtil or package.loaded.FloatTipsUtil
 local function read(fn,key) for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end end
 local function sample(left)
  local layer=read(api.AddAndPlayTips,"popupLayer")
  if layer then for i=0,layer.numChildren-1 do
   local root=layer:GetChildAt(i);local com=root.asCom;local tip=com and com:GetChild("FloatTips");local word=tip and tip.asCom and tip.asCom:GetChild("WordTxt")
   if word and word.text:find("招募出卡分配待核对",1,true) and root.alpha>.9 then
    util.log("nativeGachaReason text="..word.text.." width="..word.width.." height="..word.height.." parentWidth="..tip.width.." parentHeight="..tip.height.." alpha="..root.alpha)
    return
   end
  end end
  if left>1 then LeanTween.delayedCall(.4,function() sample(left-1) end) else util.log("gachaReasonSamplingEndedWithoutMatch=true") end
 end
 sample(30)
end
