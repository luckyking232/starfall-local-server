return function(result,u)
 local name=WinResConfig.ExpeditionWindow.name
 u.log('NATIVE_EXP_RETURN windowOpen='..tostring(UIMgr:IsWindowOpen(name))..' bridgeExists='..tostring(UIMgr:GetWindow(name)~=nil)..' HomeOpen='..tostring(UIMgr:IsWindowOpen(WinResConfig.HomeWindow.name))..' revision='..result.store.revision())
end
