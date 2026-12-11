return function(result,u)
 if _G.codexCardObserver then Net.Send=_G.codexCardObserver.original end
 local pb=require('pb')
 local original=Net.Send
 assert(debug.getinfo(original).source=='OfflineBootstrap')
 local names={ActivateHandBookGrowReq=true,FetchHandBookRewardReq=true,SetCardFocusReq=true,ClickCardStoryEventReportReq=true}
 local base=CS.UnityEngine.Application.persistentDataPath
 local function raw() local f=assert(io.open(base..'/StarfallOffline/card-collection-research/profile.json','r'));local v=f:read('a');f:close();return v end
 local observer={original=original,records={}}
 _G.codexCardObserver=observer
 Net.Send=function(name,msg,...)
  if not names[name] then return original(name,msg,...) end
  local before=raw();local rev=result.store.revision()
  local returned=original(name,msg,...)
  local request=pb.decode('Msg',result.lastRequest)
  assert(request.head.cmd==Proto.MsgIdByName[name],'lastRequest changed')
  local sequence=request.head.sequence
  local decoded=pb.decode(name,request.body)
  local key='cardCollection:'..name..':'..result.transactionSession..':'..sequence
  local after=raw();local p=result.store.load()
  local record={name=name,msg=decoded,head={sequence=sequence},session=result.transactionSession,key=key}
  table.insert(observer.records,record)
  local f=assert(io.open(base..'/native-card-'..name..'-'..sequence..'.pb','wb'));f:write(request.body);f:close()
  local replay=require('OfflineCardCollection').new(result.store,result.transactionSession,os.time).handlers[name](decoded,{sequence=sequence})
  assert(raw()==after,'immediate replay wrote profile')
  local receipt=p.processed_transactions[key]
  if receipt then assert(u.eq(replay,receipt.result or receipt),'receipt content differs') end
  u.log('NATIVE_CARD name='..name..' sequence='..sequence..' request='..Json.encode(decoded)..' beforeRev='..rev..' afterRev='..result.store.revision()..' changed='..tostring(before~=after)..' persistedReceipt='..tostring(receipt~=nil)..' directReplayZeroWrite=true disabled='..tostring(replay._offlineDisabledReason))
  LeanTween.delayedCall(.3,function()
   local p=result.store.load()
   u.log('CARD_DELIVERED name='..name..' sequence='..sequence..' revision='..result.store.revision()..' actorGrow='..p.actor.activeHandBookGrowId..' cacheGrow='..ActorData.GetActorInfo().activeHandBookGrowId..' opal='..u.count(p,21000001))
  end)
  local function sample(left)
   local api=FloatTipsUtil;local layer
   for i=1,debug.getinfo(api.AddAndPlayTips).nups do local n,v=debug.getupvalue(api.AddAndPlayTips,i);if n=='popupLayer' then layer=v end end
   if layer then for i=0,layer.numChildren-1 do
    local root=layer:GetChildAt(i);local com=root.asCom;local tip=com and com:GetChild('FloatTips');local word=tip and tip.asCom and tip.asCom:GetChild('WordTxt')
    if word and root.alpha>.9 and word.text:find('图鉴',1,true) then u.log('CARD_REASON text='..word.text..' width='..word.width..' parentWidth='..tip.width..' height='..word.height..' parentHeight='..tip.height);return end
   end end
   if left>1 then LeanTween.delayedCall(.1,function()sample(left-1)end) end
  end
  LeanTween.delayedCall(.05,function() sample(25) end)
  return returned
 end
 local p=result.store.load();local grade=0;local pending=0
 for _,c in ipairs(p.cardList) do grade=grade+(c.grade or 0);if not c.handBookReward then pending=pending+1 end end
 u.log('CARD_BASELINE rev='..result.store.revision()..' cards='..#p.cardList..' gradeStars='..grade..' grow='..p.actor.activeHandBookGrowId..' pendingHandbook='..pending..' opal='..u.count(p,21000001))
end
