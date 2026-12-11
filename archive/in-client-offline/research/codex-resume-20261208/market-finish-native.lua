return function(result,u)
 local o=assert(codexMarketObserver);local base=CS.UnityEngine.Application.persistentDataPath
 local p=result.store.load();assert(u.count(p,21001002)==430 and u.count(p,21000003)==706255 and u.count(p,21020002)==u.count(o.baseline,21020002)+3 and u.count(p,21010103)==u.count(o.baseline,21010103)+2)
 assert(ActorData.GetItemCount(21001002)==430 and ActorData.GetItemCount(21000003)==706255 and ActorData.GetItemCount(21010103)==50)
 local fields={'actor','cardList','sceneInfos','chapters','teams','badges','wearInfos','infos','battleResults','processed_battles','gachaState','gachaInfo','expedition','expeditionResults','expeditionPrepare','expeditionRuns','ownFashions','storyData','historicalMiniGames'}
 for _,k in ipairs(fields)do assert(u.eq(p[k],o.baseline[k]),'unrelated market field changed '..k)end
 local function untouched(items)local t={};for _,r in ipairs(items)do if r.itemId~=21001002 and r.itemId~=21000003 and r.itemId~=21020002 and r.itemId~=21010103 then t[#t+1]=r end end;return t end
 assert(u.eq(untouched(p.items),untouched(o.baseline.items)))
 local counts=require('OfflineHistoricalMarket').new(result.store,result.transactionSession,'historical-mini2-research',os.time).bought()
 assert(counts[70430219]==3 and counts[70430221]==2 and counts[70430223]==1)
 local writes,refusals=0,0;assert(#o.records==7)
 for _,r in ipairs(o.records)do
  local response=assert(o.responses[tostring(r.head.sequence)])
  if r.key then assert(response.retCode==0);writes=writes+1 else assert(response.retCode==-1000);refusals=refusals+1 end
 end
 assert(writes==4 and refusals==3)
 local f=assert(io.open(base..'/offline_market_acceptance_requests.json','w'));f:write(Json.encode({session=result.transactionSession,records=o.records,responses=o.responses}));f:close()
 f=assert(io.open(base..'/StarfallOffline/historical-mini2-research/profile.json','r'));local raw=f:read('a');f:close()
 f=assert(io.open(base..'/offline_market_acceptance_profile.json','w'));f:write(raw);f:close()
 Net.Send=o.original;Net.LuaMsgDispatcher=o.dispatcher;FloatTipsUtil.ShowWarnTips=o.warn;codexMarketObserver=nil
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 u.log('MARKET_NATIVE_FINISHED realWrites=4 refusedRequests=3 requestCount=7 wheat=430 gold=706255 copper=8 highGrindstone=50 material=168 unchangedOtherBusinessFields='..#fields..' allOtherItemStacksUnchanged=true originalNetAndWarningObserversRestored=true revision='..result.store.revision())
end
