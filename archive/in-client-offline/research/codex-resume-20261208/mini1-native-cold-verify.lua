return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath
 local function read(name)local f=assert(io.open(base..'/'..name,'r'));local s=f:read('a');f:close();return s end
 local expectedRaw=read('offline_mini1_acceptance_profile.json');local target=base..'/StarfallOffline/mini1-cold-expected/profile.json'
 if CS.System.IO.File.Exists(target) then assert(CS.System.IO.File.ReadAllText(target)==expectedRaw)
 else CS.System.IO.Directory.CreateDirectory(base..'/StarfallOffline/mini1-cold-expected');local f=assert(io.open(target,'w'));f:write(expectedRaw);f:close() end
 local expected=assert(require('OfflineProfile').new_store('mini1-cold-expected').load())
 local saved=require('OfflineJson').decode(read('offline_mini1_acceptance_requests.json'))
 local now=result.store.load();assert(now.transactionSession~=saved.session)
 local fields={'actor','items','cardList','sceneInfos','chapters','teams','badges','wearInfos','infos','battleResults','processed_battles','processed_transactions','gachaState','gachaInfo','expedition','expeditionResults','expeditionPrepare','expeditionRuns','ownFashions','storyData','historicalMiniGames'}
 for _,k in ipairs(fields) do assert(u.eq(now[k],expected[k]),'cold mini1 field changed '..k) end
 local profilePath='StarfallOffline/historical-mini1-research/profile.json';local raw=read(profilePath);local rev=result.store.revision()
 local module=require('OfflineHistoricalMini1');local mini=module.new(result.store,saved.session,'historical-mini1-research',os.time)
 local pb=require('pb');local count=0
 for _,r in ipairs(saved.records) do
  local receipt=r.key and expected.processed_transactions[r.key]
  if receipt then
   local context={scope={stage=module.config()},round=r.round}
   local value=mini.handlers[r.name](r.msg,r.head,context)
   assert(u.eq(value,receipt.result.response),'old mini1 receipt differs '..r.key)
   local native=saved.responses[tostring(r.head.sequence)] or saved.responses[r.head.sequence];assert(native and native.retCode==0)
   local rsp=r.name:gsub('Req$','Rsp');assert(u.eq(pb.decode(rsp,pb.encode(rsp,value)),native.body),'mini1 native codec differs '..r.key)
   count=count+1
  end
 end
 assert(count==3 and rev==result.store.revision() and raw==read(profilePath) and expectedRaw==CS.System.IO.File.ReadAllText(target))
 local p=result.store.load();local s=p.historicalMiniGames['70060501']['70441001']
 assert(#s.records==1 and s.records[1].point==780 and s.records[1].counts[1]==25 and s.records[1].counts[2]==14 and s.records[1].counts[3]==8)
 assert(s.miniScore==780 and s.miniDailyNum==1 and s.completedHarvests==1 and s.miniDailyStat==ProtoEnum.TASK_STATE.REWARD and s.claimedTasks['70460101'] and not s.claimedTasks['70460102'])
 assert(u.count(p,21001001)==400 and u.count(p,21010102)==158 and u.count(p,21001002)==0 and ActorData.GetItemCount(21001001)==400 and ActorData.GetItemCount(21010102)==158)
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 u.log('MINI1_NATIVE_COLD status=OK version=e1830f6 oldSession='..saved.session..' newSession='..p.transactionSession..' receipts=3 originalNativeCodecs=true allOldResponseBodiesEqual=true wholeProfileBytesUnchanged=true businessFields='..#fields..' expectedSlotBytesUnchanged=true score780AndCounts25,14,8Restored=true dailyAndFirstTaskClaimsRestored=true flowerToken=400 material=158 wheat=0 nativeInventoryCacheMatches=true bareProductionNet=true revision='..rev)
end
