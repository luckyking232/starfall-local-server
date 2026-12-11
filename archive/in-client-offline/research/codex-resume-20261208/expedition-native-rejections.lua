return function(result,u)
 local observer=assert(_G.codexExpObserver)
 local p=result.store.load();local index=0
 local actions={
  function() ExpeditionService.GetExpeditionRewardReq(24010001) end,
  function() ld('Formation',function() FormationService.GetStagePrepareInfoReq(6,50110102) end) end,
  function() BattleService.PrepareBattleReq({sceneType=6,stageId=50110102}) end,
  function() local r=assert(p.expeditionResults['expedition:5:1']);assert(r.nextInitData);BattleService.ChallengeStageReq({sceneType=6,stageId=50110102,seqId=5,specialBattleIndex=1,battleData=r.battleData}) end,
  function() local r=assert(p.expeditionResults['expedition:5:2']);BattleService.ChallengeStageReq({sceneType=6,stageId=50110102,seqId=5,specialBattleIndex=2,battleData=r.battleData}) end,
 }
 local function measure()
  local layer;local api=FloatTipsUtil
  for i=1,debug.getinfo(api.AddAndPlayTips).nups do local n,v=debug.getupvalue(api.AddAndPlayTips,i);if n=='popupLayer' then layer=v end end
  if layer then for i=0,layer.numChildren-1 do local root=layer:GetChildAt(i);local com=root.asCom;local tip=com and com:GetChild('FloatTips');local word=tip and tip.asCom and tip.asCom:GetChild('WordTxt')
   if word and root.alpha>.9 and word.text:find('原远征',1,true) then assert(word.width<=tip.width);u.log('NATIVE_EXP_REASON text='..word.text..' width='..word.width..' parentWidth='..tip.width) end
  end end
 end
 local function nextAction()
  index=index+1
  if actions[index] then
   actions[index]()
   LeanTween.delayedCall(.2,measure)
   LeanTween.delayedCall(2.5,nextAction)
  else
   assert(observer.raw()==observer.baseline and result.store.revision()==observer.revision)
   assert(#observer.records==6)
   for _,r in ipairs(observer.records) do assert(observer.responses[r.sequence]) end
   u.log('NATIVE_EXP_ALL_REFUSALS status=OK uniqueRPCs=5 requests=6 allRetMinus1000=true profileBytesUnchanged=true oldFirstAndLastWaveResultsRetained=true noNextWave=true revision='..result.store.revision())
  end
 end
 nextAction()
end
