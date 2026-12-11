return function(result,util)
 local api=_G.FloatTipsUtil or package.loaded.FloatTipsUtil
 local function read(fn,key) for i=1,40 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n==key then return v end end end
 local function sample(left)
  local layer=read(api.AddAndPlayTips,"popupLayer")
  if layer then for i=0,layer.numChildren-1 do
   local r=layer:GetChildAt(i);local c=r.asCom;local t=c and c:GetChild("FloatTips");local w=t and t.asCom and t.asCom:GetChild("WordTxt")
   if w and w.text~="" then
    local ok,extent=pcall(function() return w.textWidth..","..w.textHeight end)
    util.log("warningGeometry text="..w.text.." box="..w.width..","..w.height.." extent="..(ok and extent or "unavailable").." parent="..t.width..","..t.height.." alpha="..r.alpha)
   end
  end end
  if left>1 then LeanTween.delayedCall(.4,function() sample(left-1) end) end
 end
 sample(6)
end
