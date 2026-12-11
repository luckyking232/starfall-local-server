return function(result,util)
local g=CS.FairyGUI.GRoot.inst
for i=0,g.numChildren-1 do
 local v=g:GetChildAt(i)
 util.log("rootChild name="..tostring(v.name).." visible="..tostring(v.visible).." touch="..tostring(v.touchable).." sort="..v.sortingOrder.." x="..v.x.." y="..v.y.." size="..v.width..","..v.height)
end
local prop=g:GetType():GetProperty("touchTarget")
if prop then local v=prop:GetValue(g,nil);while v do util.log("touchTarget name="..v.name.." touch="..tostring(v.touchable).." size="..v.width..","..v.height);v=v.parent end end
end
