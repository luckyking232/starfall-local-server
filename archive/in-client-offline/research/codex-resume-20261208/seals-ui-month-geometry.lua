return function(result,util)
 local w=assert(package.loaded.MonthGetWindow)
 local u
 for i=1,25 do local n,v=debug.getupvalue(w.InitBtn,i);if n=="uis" then u=v end end
 assert(u,"month UI not active")
 for _,name in ipairs({"CloseBtn","GetBtn"}) do
  local c=u.Main[name];local p=c:LocalToGlobal(CS.UnityEngine.Vector2.zero)
  util.log("monthButton="..name.." x="..p.x.." y="..p.y.." w="..c.width.." h="..c.height.." visible="..tostring(c.visible).." touchable="..tostring(c.touchable))
 end
 util.log("monthController="..u.Main.c1Ctr.selectedIndex)
end
