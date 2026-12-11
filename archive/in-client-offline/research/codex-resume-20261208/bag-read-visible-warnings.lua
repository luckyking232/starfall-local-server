return function(result,util)
 local function read(fn,key) for i=1,40 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n==key then return v end end end
 local api=_G.FloatTipsUtil or package.loaded.FloatTipsUtil
 local function sample(left)
  local layer=read(assert(api.AddAndPlayTips),"popupLayer")
  if layer then for i=0,layer.numChildren-1 do
   local r=layer:GetChildAt(i);local c=r.asCom;local t=c and c:GetChild("FloatTips")
   local w=t and t.asCom and t.asCom:GetChild("WordTxt")
   if w and w.text~="" then util.log("visibleWarning text="..w.text.." visible="..tostring(r.visible).." alpha="..r.alpha.." wordAlpha="..w.alpha) end
  end end
  if left>1 then LeanTween.delayedCall(.3,function() sample(left-1) end) end
 end
 sample(10)
end
