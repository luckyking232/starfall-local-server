return function(result,u)
 local home=UIMgr:IsWindowOpen(WinResConfig.HomeWindow.name)
 local p=result.store.load()
 u.log('LOCAL_DNS_NATIVE_HOME home='..tostring(home)..' top='..tostring(UIMgr:GetTopWindow())..' slot=arena-practice-native revision='..result.store.revision()..' session='..result.transactionSession..' netSource='..tostring(debug.getinfo(Net.Send).source)..' records='..tostring(p.localArena and p.localArena.recordOrder and #p.localArena.recordOrder or 0)..' noForcedWindow=true')
end
