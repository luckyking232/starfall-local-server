return function(result,util)
 local t=CS.UnityEngine.Time
 util.log("runtimeUI frame="..t.frameCount.." timeScale="..t.timeScale.." delta="..t.unscaledDeltaTime.." screen="..CS.UnityEngine.Screen.width.."x"..CS.UnityEngine.Screen.height)
 local w=package.loaded.FormationWindow;local alive=false
 if w then for i=1,80 do local n,v=debug.getupvalue(w.InitBtn,i);if n=="uis" then alive=v~=nil end end end
 util.log("formationUISource="..tostring(w and debug.getinfo(w.InitBtn).source).." formationUisAlive="..tostring(alive))
 local ok,err=pcall(function()
  local root=CS.FairyGUI.GRoot.inst
  util.log("rootChildren="..root.numChildren.." rootSize="..root.width.."x"..root.height)
  for i=0,math.min(root.numChildren-1,24) do local c=root:GetChildAt(i);util.log("rootChild index="..i.." name="..c.name.." visible="..tostring(c.visible).." touchable="..tostring(c.touchable).." alpha="..c.alpha) end
 end)
 if not ok then util.log("rootInspectionUnavailable="..tostring(err)) end
end
