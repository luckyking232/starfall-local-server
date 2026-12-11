return function(result,util)
local function uis_of(fn)
 if type(fn)~="function" then return end
 for i=1,30 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n=="uis" and v then return v end end
end
local function button(label,b)
 if not b then return end
 local a=b:LocalToGlobal(Vector2.zero);local z=b:LocalToGlobal(Vector2(b.width,b.height))
 util.log(label.." x="..((a.x+z.x)/2).." y="..((a.y+z.y)/2).." visible="..tostring(b.visible).." touchable="..tostring(b.touchable))
end
local m=package.loaded.MonthGetWindow
if m then local u=uis_of(m.InitBtn);if u then button("monthClose",u.Main.CloseBtn);button("monthGet",u.Main.GetBtn) end end
end
