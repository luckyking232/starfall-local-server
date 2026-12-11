return function(result,util)
 local frame=CS.UnityEngine.Time.frameCount
 local name=WinResConfig.FormationWindow.name
 for _,method in ipairs({"IsWindowOpen","IsWindowInList","GetTopWindow"}) do
  local ok,v=pcall(function() if method=="GetTopWindow" then return UIMgr[method](UIMgr) else return UIMgr[method](UIMgr,name) end end)
  util.log("manager "..method.." ok="..tostring(ok).." value="..tostring(v))
 end
 local ok,err=pcall(function()
  local b=UIMgr:GetWindow(name);util.log("managerBridgePresent="..tostring(b~=nil))
  if b then local c=b.contentPane;util.log("bridgePaneId="..tostring(c and c.id).." visible="..tostring(c and c.visible).." touchable="..tostring(c and c.touchable)) end
 end);if not ok then util.log("bridgeReadFailed="..tostring(err)) end
 local w=assert(package.loaded.FormationWindow)
 for _,key in ipairs({"InitBtn","ClickBattle","OnInit","OnClose"}) do
  local fn=w[key];local info=debug.getinfo(fn);local names={}
  for i=1,info.nups do local n,v=debug.getupvalue(fn,i);names[#names+1]=n
   if n=="uis" or n=="contentPane" or n=="stageConfig" or n=="sceneType" or n=="formationParam" then
    local extra=""
    if n=="uis" and v then extra=" root="..tostring(v.root and v.root.id) elseif n=="contentPane" and v then extra=" id="..v.id elseif n=="stageConfig" and v then extra=" id="..v.id elseif n=="sceneType" then extra=" value="..tostring(v) end
    util.log("upvalue "..key.." "..n.." found=true nil="..tostring(v==nil)..extra)
   end
  end
  util.log("upvalueNames "..key.." nups="..info.nups.." names="..table.concat(names,","))
 end
 util.log("uiSnapshotSameFrame="..tostring(frame==CS.UnityEngine.Time.frameCount).." frame="..frame.." timeScale="..CS.UnityEngine.Time.timeScale)
end
