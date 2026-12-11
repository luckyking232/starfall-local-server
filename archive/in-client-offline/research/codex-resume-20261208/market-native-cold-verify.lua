return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath
 local function read(name)local f=assert(io.open(base..'/'..name,'r'));local s=f:read('a');f:close();return s end
 local expectedRaw=read('offline_market_acceptance_profile.json');local target=base..'/StarfallOffline/market-cold-expected/profile.json'
 if CS.System.IO.File.Exists(target) then assert(CS.System.IO.File.ReadAllText(target)==expectedRaw)
 else CS.System.IO.Directory.CreateDirectory(base..'/StarfallOffline/market-cold-expected');local f=assert(io.open(target,'w'));f:write(expectedRaw);f:close() end
 local expected=assert(require('OfflineProfile').new_store('market-cold-expected').load())
 local saved=require('OfflineJson').decode(read('offline_market_acceptance_requests.json'))
 local now=result.store.load();assert(now.transactionSession~=saved.session)
 local fields={'actor','items','cardList','sceneInfos','chapters','teams','badges','wearInfos','infos','battleResults','processed_battles','processed_transactions','gachaState','gachaInfo','expedition','expeditionResults','expeditionPrepare','expeditionRuns','ownFashions','storyData','historicalMiniGames','historicalMarkets'}
 for _,k in ipairs(fields)do assert(u.eq(now[k],expected[k]),'cold market field changed '..k)end
 local profilePath='StarfallOffline/historical-mini2-research/profile.json';local raw=read(profilePath);local rev=result.store.revision()
 local module=require('OfflineHistoricalMarket');local market=module.new(result.store,saved.session,'historical-mini2-research',os.time)
 local pb=require('pb');local count=0
 for _,r in ipairs(saved.records)do
  local receipt=r.key and expected.processed_transactions[r.key]
  if receipt then
   local context={domain=market,scope={stage=market.config(),info={baseInfo={activityId=70060502}}},gridId=r.msg.gridId,buyCount=r.msg.buyCount}
   local value=market.handlers[r.name](r.msg,r.head,context)
   assert(u.eq(value,receipt.result.response),'old market receipt differs '..r.key)
   local native=assert(saved.responses[tostring(r.head.sequence)]);assert(native.retCode==0)
   local bytes=native.bodyHex:gsub('%x%x',function(h)return string.char(tonumber(h,16))end)
   assert(u.eq(pb.decode('ActivityStageShopBuyRsp',pb.encode('ActivityStageShopBuyRsp',value)),pb.decode('ActivityStageShopBuyRsp',bytes)),'market native codec differs '..r.key)
   count=count+1
  end
 end
 assert(count==4 and rev==result.store.revision() and raw==read(profilePath) and expectedRaw==CS.System.IO.File.ReadAllText(target))
 local p=result.store.load();local counts=market.bought()
 assert(counts[70430219]==3 and counts[70430221]==2 and counts[70430223]==1 and not counts[70430211] and not counts[70430214] and not counts[70430231])
 assert(u.count(p,21001002)==430 and u.count(p,21000003)==706255 and u.count(p,21020002)==8 and u.count(p,21010103)==50 and u.count(p,21010102)==168)
 assert(ActorData.GetItemCount(21001002)==430 and ActorData.GetItemCount(21000003)==706255 and ActorData.GetItemCount(21010103)==50)
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 u.log('MARKET_NATIVE_COLD status=OK version=28457fd oldSession='..saved.session..' newSession='..p.transactionSession..' receipts=4 originalNativeCodecs=true allOldResponseBodiesEqual=true wholeProfileBytesUnchanged=true businessFields='..#fields..' expectedSlotBytesUnchanged=true boughtMapAndRefusalsRestored=true wheat=430 gold=706255 copper=8 highGrindstone=50 material=168 nativeInventoryCacheMatches=true bareProductionNet=true revision='..rev)
end
