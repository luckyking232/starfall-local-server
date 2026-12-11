return function(result,util)
 local p=result.store.load()
 local key="bag:UseItemReq:87:63"
 local r=assert(p.processed_transactions[key]).result
 assert(#r.items==1 and r.items[1].item.tupleType==2 and r.items[1].isNew==false)
 local drop=r.items[1];local card
 for _,c in ipairs(p.cardList) do if c.cardId==drop.item.itemId then card=c end end
 assert(card and card.cardUid==drop.item.uid)
 assert(not ActorData.GetItemInfoByUid(100011),"invitation source still present")
 util.log("ownedCardConversion cardId="..card.cardId.." cardUid="..card.cardUid.." cardCount="..#p.cardList.." isNew=false source100011Consumed=true")
 for _,item in ipairs(drop.changeItem) do
  local row
  for _,v in ipairs(p.items) do if v.itemUid==item.uid then row=v end end
  assert(row and row.itemId==item.itemId and ActorData.GetItemCount(item.itemId)==util.count(p,item.itemId))
  util.log("conversionAward id="..item.itemId.." quantity="..item.count.." uid="..item.uid.." storedTotal="..row.count.." runtime="..ActorData.GetItemCount(item.itemId))
 end
end
