return function(result,util)
 local function read(fn,key) for i=1,40 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n==key then return v end end end
 local ui=assert(read(assert(package.loaded.MainOpalExchangeWindow).UpdateInfo,"uis"))
 local btn=assert(ui.Main.Popup_Opal.BtnGroup.root:GetChild("Popup_S_Green_Btn"))
 local v=btn
 while v do
  local p=v:LocalToGlobal(CS.UnityEngine.Vector2.zero)
  util.log("exchangePath "..tostring(v.name).." vis="..tostring(v.visible).." touch="..tostring(v.touchable).." gray="..tostring(v.grayed).." opaque="..tostring(v.asCom and v.asCom.opaque).." xy="..p.x..","..p.y.." size="..v.width..","..v.height.." sort="..v.sortingOrder)
  v=v.parent
 end
 local g=CS.FairyGUI.GRoot.inst
 for i=0,g.numChildren-1 do local r=g:GetChildAt(i);util.log("top "..i.." name="..r.name.." vis="..tostring(r.visible).." touch="..tostring(r.touchable).." sort="..r.sortingOrder) end
 local prop=g:GetType():GetProperty("touchTarget")
 if prop then local r=prop:GetValue(g,nil);while r do util.log("exchangeTouch="..r.name);r=r.parent end end
 local main=ui.Main.root
 for i=0,main.numChildren-1 do
  local r=main:GetChildAt(i);local p=r:LocalToGlobal(CS.UnityEngine.Vector2.zero)
  util.log("mainChild "..i.." name="..r.name.." xy="..p.x..","..p.y.." size="..r.width..","..r.height.." vis="..tostring(r.visible).." touch="..tostring(r.touchable).." opaque="..tostring(r.asCom and r.asCom.opaque))
 end
 local stage=CS.FairyGUI.Stage.inst
 local methods=stage:GetType():GetMethods()
 for i=0,methods.Length-1 do local m=methods[i];if m.Name:find("TouchTarget") or m.Name:find("HitTest") then util.log("stageMethod "..tostring(m)) end end
 local target=stage:GetType():GetProperty("touchTarget")
 if target then local r=target:GetValue(stage,nil);util.log("stageLastTouch="..tostring(r).." owner="..tostring(r and r.gOwner)) end
end
