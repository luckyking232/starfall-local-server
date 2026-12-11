return function(result,u)
 u.log('MINI_CURRENT_WINDOW top='..tostring(UIMgr:GetTopWindow())..' main='..tostring(UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameMainWindow.name))..' task='..tostring(UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameTaskWindow.name))..' record='..tostring(UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameRecordWindow.name))..' reward='..tostring(UIMgr:IsWindowOpen(WinResConfig.GetItemTipsWindow.name))..' revision='..result.store.revision())
end
