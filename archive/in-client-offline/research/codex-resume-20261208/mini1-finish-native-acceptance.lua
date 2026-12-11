return function(result,u)
 local o=assert(codexMini1Observer);local a=assert(codexMini1Lifecycle);local base=CS.UnityEngine.Application.persistentDataPath
 local p=result.store.load();local s=p.historicalMiniGames['70060501']['70441001']
 assert(#s.records==1 and s.records[1].point==780 and s.records[1].counts[1]==25 and s.records[1].counts[2]==14 and s.records[1].counts[3]==8)
 assert(s.miniScore==780 and s.miniDailyScore==780 and s.miniHighScore==780 and s.miniDailyNum==1 and s.completedHarvests==1)
 assert(s.miniDailyStat==ProtoEnum.TASK_STATE.REWARD and s.claimedTasks['70460101'] and not s.claimedTasks['70460102'])
 assert(u.count(p,21001001)==400 and u.count(p,21001002)==0 and u.count(p,21010102)==158 and not p.historicalMiniGames['70060502'])
 local fields={'actor','cardList','sceneInfos','chapters','teams','badges','wearInfos','infos','battleResults','processed_battles','gachaState','gachaInfo','expedition','expeditionResults','expeditionPrepare','expeditionRuns','ownFashions','storyData'}
 for _,k in ipairs(fields) do assert(u.eq(p[k],o.baseline[k]),'unrelated field changed '..k) end
 local function untouched(items)local t={};for _,r in ipairs(items) do if r.itemId~=21001001 and r.itemId~=21010102 then t[#t+1]=r end end;return t end
 assert(u.eq(untouched(p.items),untouched(o.baseline.items)))
 local writes=0;for _,r in ipairs(o.records) do if r.key then writes=writes+1 end end;assert(writes==3)
 local f=assert(io.open(base..'/offline_mini1_acceptance_requests.json','w'));f:write(Json.encode({session=result.transactionSession,records=o.records,responses=o.responses}));f:close()
 local source=assert(io.open(base..'/StarfallOffline/historical-mini1-research/profile.json','r'));local raw=source:read('a');source:close()
 f=assert(io.open(base..'/offline_mini1_acceptance_profile.json','w'));f:write(raw);f:close()
 if a.watch then UpdateManager.RemoveUpdateHandler(a.watch) end
 for _,name in ipairs({'ActivityMiniGameCountdownWindow','ActivityMiniGameSubmitWindow'}) do local row=a[name];row.window.OnClose=row.original end
 Net.Send=o.original;Net.LuaMsgDispatcher=o.dispatcher;assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 codexMini1Observer=nil;codexMini1Lifecycle=nil
 u.log('MINI1_NATIVE_FINISHED realWrites=3 originalNaturalScore=780 counts=25,14,8 flowerToken=400 material=158 wheat=0 unchangedOtherBusinessFields='..#fields..' allOtherItemStacksUnchanged=true originalWindowAndNetObserversRestored=true revision='..result.store.revision())
end
