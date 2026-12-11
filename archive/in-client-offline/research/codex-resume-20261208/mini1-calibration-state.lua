return function(result,u)
 local o=assert(codexMini1Calibration);local c=Activity1_MiniGameController
 local t=c.GetElapseTime();local paused=c.IsPaused()
 assert(o.baselineRaw==o.raw() and o.revision==result.store.revision() and not result.store.load().historicalMiniGames and #o.requests==0)
 u.log('MINI1_CAL_STATE top='..tostring(UIMgr:GetTopWindow())..' elapsed='..t..' paused='..tostring(paused)..' wholeProfileBytesUnchanged=true transactionRequests=0 revision='..result.store.revision())
 if paused then
  o.pausedAt=t
  LeanTween.delayedCall(1,function()
   assert(c.IsPaused() and c.GetElapseTime()==t and o.raw()==o.baselineRaw)
   u.log('MINI1_CAL_CONFIRM_HELD elapsed='..t..' heldSeconds=1 originalControllerPaused=true wholeProfileBytesUnchanged=true')
  end)
 elseif o.pausedAt then
  assert(t>o.pausedAt,'cancel did not resume original elapsed time')
  u.log('MINI1_CAL_CANCEL_RESUMED oldElapsed='..o.pausedAt..' currentElapsed='..t..' transactionRequests=0 wholeProfileBytesUnchanged=true')
 end
end
