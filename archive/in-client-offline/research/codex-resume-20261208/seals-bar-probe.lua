return function(result,util)
local ui
for i=1,30 do local n,v=debug.getupvalue(package.loaded.SealWindow.OnInit,i);if not n then break end;if n=="uis" then ui=v end end
assert(ui)
for _,pair in ipairs({{"currency",ui.Main.CurrencyReturn.root},{"synthesis",ui.Main.SynthesisBtn},{"wear",ui.Main.WearRegion.root},{"window",ui.root}}) do
 local label,v=pair[1],pair[2]
 local a=v:LocalToGlobal(Vector2.zero);local b=v:LocalToGlobal(Vector2(v.width,v.height))
 util.log(label.." bounds="..a.x..","..a.y.."-"..b.x..","..b.y.." sort="..v.sortingOrder.." opaque="..tostring(v.asCom and v.asCom.opaque).." touch="..tostring(v.touchable))
end
end
