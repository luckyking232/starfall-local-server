return function(result,u)
 local o=assert(codexMini1Calibration);local c=Activity1_MiniGameController
 assert(UIMgr:GetTopWindow()==WinResConfig.ActivityMiniGameSubmitWindow.name)
 assert(c.GetElapseTime()>30 and o.pausedAt and o.pausedAt<30 and o.raw()==o.baselineRaw and result.store.revision()==o.revision and #o.requests==0)
 local w=assert(package.loaded.ActivityMiniGameSubmitWindow)
 local function find(fn,key,depth,seen)
  seen=seen or {};if depth<=0 or seen[fn] then return end;seen[fn]=true
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if type(v)=='function' then local x=find(v,key,depth-1,seen);if x then return x end end end
 end
 local ui=find(w.InitBtn,'uis',4)
 assert(ui and ui.Main.ItemList.numItems==0)
 u.log('MINI1_CAL_NATURAL_ZERO_UNSUBMITTED originalResultText='..ui.Main.NumberTxt.text..' elapsed='..c.GetElapseTime()..' transactionRequests=0 wholeProfileBytesUnchanged=true notExitConfirmationAcceptance=true')
 -- Diagnostic cleanup only. Do not click the original submit button or invent zero-score accounting.
 UIMgr:CloseToWindow(WinResConfig.ActivityMiniGameMainWindow.name)
 LeanTween.delayedCall(.8,function()
  assert(UIMgr:GetTopWindow()==WinResConfig.ActivityMiniGameMainWindow.name)
  assert(o.raw()==o.baselineRaw and result.store.revision()==o.revision and not result.store.load().historicalMiniGames and #o.requests==0)
  for _,row in pairs(o.windows)do row.window.OnClose=row.close end
  Net.Send=o.send;FloatTipsUtil.ShowWarnTips=o.warn;codexMini1Calibration=nil
  assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
  u.log('MINI1_CAL_FINISHED actualOriginalConfirmCancelResumed=true diagnosticAbandonedUnsubmittedZero=true exitYesDeferredUnclaimed=true transactionRequests=0 wholeProfileBytesUnchanged=true noScoreOrRewardLedger=true originalObserversRestored=true revision='..result.store.revision())
 end)
end
