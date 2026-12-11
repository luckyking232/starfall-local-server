return function(result,util)
local m=assert(package.loaded.SealWindow)
local ui
for i=1,30 do local n,v=debug.getupvalue(m.OnInit,i);if not n then break end;if n=="uis" then ui=v end end
assert(ui,"seal view is not open")
local b=ui.Main.SynthesisBtn
local p=b:LocalToGlobal(Vector2.zero);local q=b:LocalToGlobal(Vector2(b.width,b.height))
util.log("synthesisBtn center="..((p.x+q.x)/2)..","..((p.y+q.y)/2).." visible="..tostring(b.visible).." touchable="..tostring(b.touchable).." grayed="..tostring(b.grayed).." mainTouchable="..tostring(ui.Main.root.touchable).." controller="..ui.Main.c1Ctr.selectedIndex)
end
