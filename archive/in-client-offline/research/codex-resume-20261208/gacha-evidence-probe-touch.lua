return function(result,util)
 local root=CS.FairyGUI.GRoot.inst
 local function sample(left)
  local target=root.touchTarget
  if target then
   local n=0
   while target and n<9 do util.log("gachaTouchAncestor id="..tostring(target.id).." name="..tostring(target.name).." type="..tostring(target).." visible="..tostring(target.visible).." touchable="..tostring(target.touchable));target=target.parent;n=n+1 end
   return
  end
  if left>1 then LeanTween.delayedCall(.05,function() sample(left-1) end) else util.log("gachaTouchSamplingNoTarget=true") end
 end
 local w=assert(package.loaded.LotteryWindow);local u
 for i=1,debug.getinfo(w.InitBtn).nups do local n,v=debug.getupvalue(w.InitBtn,i);if n=="uis" then u=v end end
 local list=assert(u.Main.CardShowRegion.FunctionList)
 util.log("gachaFunctionList touchable="..tostring(list.touchable).." visible="..tostring(list.visible).." opaque="..tostring(list.opaque).." scrollPane="..tostring(list.scrollPane~=nil))
 sample(100)
end
