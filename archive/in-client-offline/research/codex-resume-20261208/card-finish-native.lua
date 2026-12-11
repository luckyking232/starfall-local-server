return function(result,u)
 local observer=assert(_G.codexCardObserver)
 local p=result.store.load();local base=CS.UnityEngine.Application.persistentDataPath
 assert(p.actor.activeHandBookGrowId==24041102 and u.count(p,21000001)==3510)
 for _,c in ipairs(p.cardList) do assert(c.handBookReward==true);assert((c.focus==true)==(c.cardId==10000144)) end
 for _,id in ipairs({85010001,85010002,85041171}) do assert(CardMgr.CheckClicked(10000117,id)) end
 assert(CardMgr.CheckClicked(10000144,85010001))
 local f=assert(io.open(base..'/native-card-requests.json','w'));f:write(Json.encode(observer.records));f:close()
 local count=0;for _,r in ipairs(observer.records) do if p.processed_transactions[r.key] then count=count+1 end end
 Net.Send=observer.original;assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 _G.codexCardObserver=nil
 u.log('NATIVE_CARD_FINISH records='..#observer.records..' realReceipts='..count..' activeGrow=24041102 all47HandbooksClaimed=true focusedOnly10000144=true storiesAndVoiceRead=true opal=3510 revision='..result.store.revision()..' observerRemoved=true bareProductionNet=true')
 u.log('SCOPE wardrobe screenshot opened BadgeWindow after unconfirmed navigation; not counted as wardrobe acceptance. Owned alternate fashion positive new-write not claimed.')
end
