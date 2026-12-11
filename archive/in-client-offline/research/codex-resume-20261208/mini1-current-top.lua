return function(result,u)
 u.log('MINI1_CURRENT_TOP window='..tostring(UIMgr:GetTopWindow())..' originalHome='..tostring(UIMgr:IsWindowOpen(WinResConfig.HomeWindow.name))..' historicalMain='..tostring(UIMgr:IsWindowOpen(WinResConfig.ActivityMiniGameMainWindow.name))..' actorSettings='..tostring(UIMgr:IsWindowOpen(WinResConfig.ActorInfoWindow.name))..' revision='..result.store.revision())
end
