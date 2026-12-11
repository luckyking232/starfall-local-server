return function(result,u)
 local o=assert(codexMini1Calibration)
 assert(UIMgr:GetTopWindow()==WinResConfig.ActivityMiniGameMainWindow.name)
 assert(o.exitWarn=='退出结算待核对，未计入收获' and o.raw()==o.baselineRaw and result.store.revision()==o.revision and not result.store.load().historicalMiniGames and #o.requests==0)
 for _,row in pairs(o.windows)do row.window.OnClose=row.close end
 Net.Send=o.send;FloatTipsUtil.ShowWarnTips=o.warn;codexMini1Calibration=nil
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 u.log('MINI1_EXIT_FINISHED actualOriginalExitConfirmation=true actualOriginalYesButton=true explicitDeferredExitReturnedOriginalMain=true transactionRequests=0 wholeProfileBytesUnchanged=true noScoreOrRewardLedger=true originalObserversRestored=true revision='..result.store.revision())
end
