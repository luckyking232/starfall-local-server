return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath
 local function read(name)local f=assert(io.open(base..'/'..name,'r'));local s=f:read('a');f:close();return s end
 local expectedRaw=read('offline_mini2_acceptance_profile.json');local target=base..'/StarfallOffline/mini2-cold-expected/profile.json'
 if CS.System.IO.File.Exists(target) then assert(CS.System.IO.File.ReadAllText(target)==expectedRaw)
 else CS.System.IO.Directory.CreateDirectory(base..'/StarfallOffline/mini2-cold-expected');local f=assert(io.open(target,'w'));f:write(expectedRaw);f:close() end
 local expected=assert(require('OfflineProfile').new_store('mini2-cold-expected').load())
 local saved=require('OfflineJson').decode(read('offline_mini2_acceptance_requests.json'))
 local now=result.store.load();assert(now.transactionSession~=saved.session)
 local fields={'actor','items','cardList','sceneInfos','chapters','teams','badges','wearInfos','infos','battleResults','processed_battles','processed_transactions','gachaState','gachaInfo','expedition','expeditionResults','expeditionPrepare','expeditionRuns','ownFashions','storyData','historicalMiniGames'}
 for _,k in ipairs(fields) do assert(u.eq(now[k],expected[k]),'cold mini field changed '..k) end
 local profilePath='StarfallOffline/historical-mini2-research/profile.json';local raw=read(profilePath);local rev=result.store.revision()
 local module=require('OfflineHistoricalMini2');local mini=module.new(result.store,saved.session,'historical-mini2-research',os.time)
 local pb=require('pb');local count=0
 for _,r in ipairs(saved.records) do
  local receipt=r.key and expected.processed_transactions[r.key]
  if receipt then
   local context={scope={stage=module.config()},round=r.round}
   local value=mini.handlers[r.name](r.msg,r.head,context)
   assert(u.eq(value,receipt.result.response),'old receipt response differs '..r.key)
   local native=saved.responses[tostring(r.head.sequence)] or saved.responses[r.head.sequence];assert(native and native.retCode==0)
   local rsp=r.name:gsub('Req$','Rsp');assert(u.eq(pb.decode(rsp,pb.encode(rsp,value)),native.body),'native replay codec differs '..r.key)
   count=count+1
  end
 end
 assert(count==5 and rev==result.store.revision() and raw==read(profilePath) and expectedRaw==CS.System.IO.File.ReadAllText(target))
 local p=result.store.load();local s=p.historicalMiniGames['70060502']['70441002']
 assert(#s.records==2 and s.records[1].point==1237 and s.records[2].point==788 and s.miniScore==2025 and s.miniHighScore==1237 and s.miniDailyNum==2 and s.completedHarvests==2)
 assert(s.miniDailyStat==ProtoEnum.TASK_STATE.REWARD and s.claimedTasks['70460201'] and s.claimedTasks['70460202'] and not s.claimedTasks['70460203'])
 assert(u.count(p,21001002)==700 and u.count(p,21010102)==168 and ActorData.GetItemCount(21001002)==700 and ActorData.GetItemCount(21010102)==168)
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 u.log('MINI_NATIVE_COLD status=OK version=c01f0e7 oldSession='..saved.session..' newSession='..p.transactionSession..' receipts=5 originalNativeCodecs=true allOldResponseBodiesEqual=true wholeProfileBytesUnchanged=true businessFields='..#fields..' expectedSlotBytesUnchanged=true twoScoresRestored=1237,788 dailyAndTwoTaskClaimsRestored=true wheat=700 material=168 nativeInventoryCacheMatches=true bareProductionNet=true revision='..rev)
end
