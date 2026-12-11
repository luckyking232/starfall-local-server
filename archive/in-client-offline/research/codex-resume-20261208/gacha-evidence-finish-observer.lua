return function(result,util)
 local send
 for i=1,debug.getinfo(Net.Send).nups do local n,v=debug.getupvalue(Net.Send,i);if n=="send" then send=v end end
 assert(type(send)=="function" and debug.getinfo(send).source=="OfflineBootstrap","unexpected diagnostic wrapper")
 Net.Send=send
 local p=result.store.load();local expected=require("OfflineProfile").new_store("battle-control-cold-expected").load()
 for _,key in ipairs({"gachaState","gachaInfo","cardList"}) do assert(util.eq(p[key],expected[key]),"native gacha changed "..key) end
 for _,r in ipairs(expected.items) do if r.itemId==21000001 and (r.expireStamp or 0)==0 then r.count=r.count+3000 end end
 assert(util.eq(p.items,expected.items),"native gacha balances differ beyond explicit fixture")
 assert(#ActorData.GetCardList()==#p.cardList)
 util.log("nativeGachaFinalChecked=true gachaStateUnchanged=true cardsUnchanged=true runtimeCards="..#p.cardList.." opal="..util.count(p,21000001).." premium="..util.count(p,21000002).." energy="..util.count(p,21000004).." revision="..result.store.revision().." observerRemoved=true bareProductionNet="..tostring(debug.getinfo(Net.Send).source=="OfflineBootstrap"))
end
