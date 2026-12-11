return function(result,u)
 local before=result.store.load();local rev=result.store.revision();local state=before.historicalMiniGames['70060502']['70441002']
 assert(rev==606 and #state.records==1 and state.records[1].point==1237)
 assert(UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameSubmitWindow.name))
 UIMgr:CloseToWindow(WinResConfig.Activity2MiniGameMainWindow.name)
 LeanTween.delayedCall(1,function()
  assert(u.eq(before,result.store.load()) and rev==result.store.revision())
  assert(UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameMainWindow.name) and not UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameWindow.name))
  u.log('MINI_DIAGNOSTIC_UNSUBMITTED_CLOSED point=858 noSubmitRPC=true originalCloseToWindowAPI=true submittedRecord1237Preserved=true wholeProfileUnchanged=true revision='..rev)
 end)
end
