return function(result,u)
 assert(UIMgr:GetTopWindow()==WinResConfig.ActivityMiniGameMainWindow.name)
 local p=result.store.load();assert(u.count(p,21001001)==400 and u.count(p,21010102)==158)
 u.log('MINI1_NATIVE_MAIN_AFTER_CLAIMS topMain=true flowerToken=400 material=158 revision='..result.store.revision())
end
