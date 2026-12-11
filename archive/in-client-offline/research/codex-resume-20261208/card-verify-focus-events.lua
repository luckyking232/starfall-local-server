return function(result,u)
 local p=result.store.load();local focuses={};local fcount=0
 for _,c in ipairs(p.cardList) do if c.focus then focuses[c.cardId]=true;fcount=fcount+1 end end
 assert(fcount==1 and focuses[10000144])
 for _,c in ipairs(ActorData.GetCardList()) do assert((c.focus==true)==(focuses[c.cardId]==true)) end
 local sorted=CardData.GetSortCardList(nil,true);assert(sorted[1].cardId==10000144)
 local ids={10000144,10000191,10000146,10000139,10000113,10000109}
 for _,id in ipairs(ids) do
  local event=TableData.GetConfig(id,'BaseCard').fashion_id
  assert(CardMgr.CheckClicked(id,event))
  assert(not RedDotCard.CanCardNew(id))
  local found=false
  for _,row in ipairs(p.infos) do if row.cardId==id then for _,v in ipairs(row.eventIds) do assert(type(v)=='number');if v==event then found=true end end end end
  assert(found)
 end
 u.log('NATIVE_FOCUS_EVENTS_CHECK focused=10000144 storedAndCacheEqual=true focusedSortFirst=10000144 sixDefaultEventsStoredAndCacheRead=true noNestedArrays=true revision='..result.store.revision())
end
