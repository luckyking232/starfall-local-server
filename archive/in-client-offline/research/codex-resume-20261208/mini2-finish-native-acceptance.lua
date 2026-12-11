return function(result,u)
 local o=assert(codexMiniObserver);local a=assert(codexGuardAudit);local base=CS.UnityEngine.Application.persistentDataPath
 local p=result.store.load();local s=p.historicalMiniGames['70060502']['70441002']
 assert(#s.records==2 and s.records[1].point==1237 and s.records[2].point==788 and s.miniScore==2025 and s.miniHighScore==1237 and s.completedHarvests==2 and s.miniDailyNum==2)
 assert(s.miniDailyStat==ProtoEnum.TASK_STATE.REWARD and s.claimedTasks['70460201'] and s.claimedTasks['70460202'] and not s.claimedTasks['70460203'])
 assert(u.count(p,21001002)==700 and u.count(p,21010102)==168 and u.count(p,21000001)==3510 and u.count(p,21000003)==696255 and u.count(p,21000004)==414)
 local fields={'actor','cardList','sceneInfos','chapters','teams','badges','wearInfos','infos','battleResults','processed_battles','gachaState','gachaInfo','expedition','expeditionResults','expeditionPrepare','expeditionRuns','ownFashions','storyData'}
 for _,k in ipairs(fields) do assert(u.eq(p[k],o.baseline[k]),'unrelated business field changed '..k) end
 local function untouched(items)local t={};for _,r in ipairs(items) do if r.itemId~=21001002 and r.itemId~=21010102 then t[#t+1]=r end end;return t end
 assert(u.eq(untouched(p.items),untouched(o.baseline.items)))
 local count=0;for _,r in ipairs(o.records) do if r.key then count=count+1 end end;assert(count==5)
 local saved={session=result.transactionSession,records=o.records,responses=o.responses}
 local f=assert(io.open(base..'/offline_mini2_acceptance_requests.json','w'));f:write(Json.encode(saved));f:close()
 local source=assert(io.open(base..'/StarfallOffline/historical-mini2-research/profile.json','r'));local raw=source:read('a');source:close()
 f=assert(io.open(base..'/offline_mini2_acceptance_profile.json','w'));f:write(raw);f:close()
 for _,row in ipairs(a) do row.world.step=row.guard;debug.setupvalue(row.guard,row.stepIndex,row.solver) end
 a.physics.install=a.install
 Net.Send=o.original;Net.LuaMsgDispatcher=o.dispatcher
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap' and World.step==a.classStep)
 codexMiniObserver=nil;codexGuardAudit=nil;codexSecondPhysicsMonitor=nil
 u.log('MINI_NATIVE_FINISHED realWrites=5 twoNaturalScores=1237,788 dailyAndTasksClaimed=true wheat=700 material=168 unchangedOtherBusinessFields='..#fields..' allOtherItemStacksUnchanged=true originalClassAndGuardAndNetObserversRestored=true revision='..result.store.revision())
end
