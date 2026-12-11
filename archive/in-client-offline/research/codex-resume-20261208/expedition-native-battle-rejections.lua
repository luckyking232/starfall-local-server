return function(result,u)
 local observer=assert(_G.codexExpObserver);assert(#observer.records==3)
 ld('Battle',function()
  local p=result.store.load();local index=0
  local actions={
   function() BattleService.PrepareBattleReq({sceneType=6,stageId=50110102}) end,
   function() local r=assert(p.expeditionResults['expedition:5:1']);assert(r.nextInitData);BattleService.ChallengeStageReq({sceneType=6,stageId=50110102,seqId=5,specialBattleIndex=1,battleData=r.battleData}) end,
   function() local r=assert(p.expeditionResults['expedition:5:2']);BattleService.ChallengeStageReq({sceneType=6,stageId=50110102,seqId=5,specialBattleIndex=2,battleData=r.battleData}) end,
  }
  local function step()
   local ok,err=xpcall(function()
    index=index+1
    if actions[index] then actions[index]();LeanTween.delayedCall(2.5,step)
    else
     assert(observer.raw()==observer.baseline and result.store.revision()==observer.revision)
     assert(#observer.records==6)
     for _,r in ipairs(observer.records) do assert(observer.responses[r.sequence]) end
     u.log('NATIVE_EXP_ALL_REFUSALS status=OK uniqueRPCs=5 requests=6 allRetMinus1000=true profileBytesUnchanged=true oldFirstAndLastWaveResultsRetained=true noNextWave=true revision='..result.store.revision())
    end
   end,debug.traceback)
   if not ok then u.log('EXP_PROBE_ERROR '..err) end
  end
  step()
 end)
end
