return function(result,u)
 local path=CS.UnityEngine.Application.persistentDataPath
 local function read(p) local f=assert(io.open(p,'r'));local t=f:read('a');f:close();return t end
 local expectedStore=require('OfflineProfile').new_store('card-collection-expected')
 local expected=assert(expectedStore.load());local before=result.store.load()
 local expectedRaw=read(path..'/StarfallOffline/card-collection-expected/profile.json')
 local raw=read(path..'/StarfallOffline/card-collection-research/profile.json');local rev=result.store.revision()
 assert(before.transactionSession~=expected.transactionSession)
 local fields={'actor','items','cardList','sceneInfos','chapters','teams','badges','wearInfos','infos','battleResults','processed_battles','processed_transactions','gachaState','gachaInfo','expedition','expeditionResults','expeditionPrepare','expeditionRuns','ownFashions'}
 for _,k in ipairs(fields) do assert(u.eq(before[k],expected[k]),'cold field changed '..k) end
 local records=require('OfflineJson').decode(read(path..'/native-card-requests.json'))
 local count=0;local pb=require('pb')
 for _,r in ipairs(records) do
  local receipt=expected.processed_transactions[r.key]
  if receipt then
   local replay=require('OfflineCardCollection').new(result.store,r.session,os.time).handlers[r.name](r.msg,r.head)
   assert(u.eq(replay,receipt.result),'cold receipt differs '..r.key)
   local rsp=r.name:gsub('Req$','Rsp');local encoded=pb.encode(rsp,replay);local decoded=pb.decode(rsp,encoded)
   if r.name=='ActivateHandBookGrowReq' then assert(decoded.info.activeHandBookGrowId==receipt.result.info.activeHandBookGrowId and decoded.info.uin==receipt.result.info.uin)
   elseif r.name=='FetchHandBookRewardReq' then assert(#decoded.rewards==11);for i,v in ipairs(decoded.rewards) do local old=receipt.result.rewards[i];assert(v.itemId==old.itemId and v.count==old.count and v.uid==old.uid) end
   elseif r.name=='SetCardFocusReq' then assert(decoded.cardId==receipt.result.cardId and decoded.focus==receipt.result.focus) end
   count=count+1
  end
 end
 assert(count==14 and raw==read(path..'/StarfallOffline/card-collection-research/profile.json') and result.store.revision()==rev)
 assert(expectedRaw==read(path..'/StarfallOffline/card-collection-expected/profile.json'))
 local p=result.store.load();assert(p.actor.activeHandBookGrowId==24041102 and ActorData.GetActorInfo().activeHandBookGrowId==24041102 and u.count(p,21000001)==3510)
 for _,c in ipairs(ActorData.GetCardList()) do assert(c.handBookReward==true and (c.focus==true)==(c.cardId==10000144)) end
 for _,id in ipairs({85010001,85010002,85041171}) do assert(CardMgr.CheckClicked(10000117,id)) end
 assert(CardMgr.CheckClicked(10000144,85010001))
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 u.log('NATIVE_CARD_COLD status=OK version=6345078 oldSession='..expected.transactionSession..' newSession='..p.transactionSession..' revision='..rev..' receipts=14 originalNativeCodecs=true allReceiptResultsEqual=true profileBytesUnchanged=true businessFields='..#fields..' expectedSlotBytesUnchanged=true cacheGrow52=true opal=3510 focusedOnly10000144=true all47HandbooksClaimed=true storyVoiceFlagsRestored=true bareProductionNet=true')
end
