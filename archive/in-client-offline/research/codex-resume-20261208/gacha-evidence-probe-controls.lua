return function(result,util)
 local w=assert(package.loaded.LotteryWindow);local u
 for i=1,debug.getinfo(w.InitBtn).nups do local n,v=debug.getupvalue(w.InitBtn,i);if n=="uis" then u=v end end
 assert(u);local p=u.Main.CardShowRegion;local root=CS.FairyGUI.GRoot.inst
 util.log("gachaPanel touchable="..tostring(p.root.touchable).." visible="..tostring(p.root.visible).." rootTouchable="..tostring(u.root.touchable).." rootSize="..root.width.."x"..root.height.." currentTop="..tostring(UIMgr:GetTopWindow()))
 for i=0,p.FunctionList.numChildren-1 do
  local c=p.FunctionList:GetChildAt(i);local pos=c:LocalToGlobal(CS.UnityEngine.Vector2.zero)
  util.log("gachaFunctionButton index="..i.." id="..c.id.." x="..pos.x.." y="..pos.y.." w="..c.width.." h="..c.height.." touchable="..tostring(c.touchable).." visible="..tostring(c.visible))
 end
 local target=root.touchTarget;local n=0
 while target and n<8 do util.log("lastTouchAncestor id="..target.id.." name="..target.name.." visible="..tostring(target.visible).." touchable="..tostring(target.touchable));target=target.parent;n=n+1 end
end
