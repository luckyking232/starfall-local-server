return function(result,u)
 assert(Activity1_MiniGameController.IsPaused())
 local elapsed=Activity1_MiniGameController.GetElapseTime()
 assert(not result.store.load().historicalMiniGames and result.store.revision()==605)
 LeanTween.delayedCall(1,function()
  assert(Activity1_MiniGameController.IsPaused() and Activity1_MiniGameController.GetElapseTime()==elapsed)
  u.log('MINI1_NATIVE_PAUSED originalPauseButton=true elapsedPreserved='..elapsed..' ledgerAbsent=true revision=605')
 end)
end
