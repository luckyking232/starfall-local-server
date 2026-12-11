return function(result,u)
 local o=assert(codexMini1Observer);local fn=o.entries[2].capture;local round
 for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n=='activeRound' then round=v end end
 assert(round and round.finished and round.point==780 and round.seconds==180)
 assert(round.counts[1]==25 and round.counts[2]==14 and round.counts[3]==8)
 assert(Activity1_MiniGameController.GetElapseTime()>30 and UIMgr:IsWindowOpen(WinResConfig.ActivityMiniGameSubmitWindow.name))
 assert(not result.store.load().historicalMiniGames and result.store.revision()==605 and #o.records==1)
 local w=package.loaded.ActivityMiniGameSubmitWindow
 local function find(f,key,depth)
  if depth<=0 then return end
  for i=1,debug.getinfo(f).nups do local n,v=debug.getupvalue(f,i);if n==key then return v end end
  for i=1,debug.getinfo(f).nups do local n,v=debug.getupvalue(f,i);if type(v)=='function' then local x=find(v,key,depth-1);if x then return x end end end
 end
 local ui=assert(find(w.InitBtn,'uis',4));assert(ui.Main.ItemList.numItems==3 and ui.Main.NumberTxt.text:find('780',1,true))
 for _,name in ipairs({'AgainBtn','CloseBtn'}) do local b=ui.Main[name];local p=b:LocalToGlobal(Vector2.zero);local q=b:LocalToGlobal(Vector2(b.width,b.height));u.log('MINI1_RESULT_CONTROL name='..name..' x='..p.x..' y='..p.y..' x2='..q.x..' y2='..q.y) end
 o.expectedRound={id=round.id,counts={25,14,8},point=780,seconds=180}
 u.log('MINI1_NATIVE_NATURAL_RESULT originalCounts=25,14,8 originalWeightedScore=780 trustedRoundMatches=true elapsed='..Activity1_MiniGameController.GetElapseTime()..' originalThreeFlowerTiles=true noLedgerOrPlayRPCBeforeOriginalButton=true revision=605')
end
