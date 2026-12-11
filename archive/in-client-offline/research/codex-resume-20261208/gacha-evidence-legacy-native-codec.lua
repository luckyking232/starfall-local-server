return function(result,util)
 assert(debug.getinfo(Net.Send).source=="OfflineBootstrap")
 local before=result.store.load();local revision=result.store.revision();local path=CS.UnityEngine.Application.persistentDataPath.."/StarfallOffline/seals-ui-research/profile.json";local bytes=CS.System.IO.File.ReadAllText(path)
 local expected=require("OfflineProfile").new_store("battle-control-cold-expected").load()
 assert(util.eq(before.gachaState,expected.gachaState),"gacha state changed at cold")
 local codec=require("pb");local n,cards=0,0
 for key,entry in pairs(before.processed_transactions or {}) do
  local session,seq=key:match("^gacha:DoGachaReq:(%d+):(%d+)$")
  if session then
   local old=require("OfflineGacha").new(result.store,tonumber(session))
   local response=old.handlers.DoGachaReq({gachaMode=0},{sequence=tonumber(seq)})
   assert(util.eq(response,entry.result),"old actual receipt rejected or changed "..key)
   local raw=codec.encode("DoGachaRsp",response);local decoded=codec.decode("DoGachaRsp",raw)
   assert(decoded.poolId==response.poolId and #decoded.drops==#response.drops,"native gacha pb shape mismatch")
   for i,drop in ipairs(response.drops) do
    local r=decoded.drops[i];assert(r.item.uid==drop.item.uid and r.item.itemId==drop.item.itemId and r.item.count==drop.item.count and (not not r.isNew)==(not not drop.isNew),"native gacha card tuple changed")
    assert(#(r.changeItem or {})==#(drop.changeItem or {}),"native conversion count changed")
    for j,item in ipairs(drop.changeItem or {}) do local got=r.changeItem[j];assert(got.itemId==item.itemId and got.count==item.count and (got.uid or 0)==(item.uid or 0),"native conversion tuple changed") end
   end
   n=n+1;cards=cards+#response.drops
   util.log("legacyActualGachaNativeCodec key="..key.." drops="..#response.drops.." pbBytes="..#raw)
  end
 end
 assert(n==12 and cards==93,"unexpected legacy gacha evidence count")
 assert(util.eq(before,result.store.load()) and revision==result.store.revision() and bytes==CS.System.IO.File.ReadAllText(path),"native legacy gacha replay wrote profile")
 util.log("legacyActualGachaReplayCount="..n.." cardTupleCount="..cards.." nativePbRoundtrip=true profileBytesUnchanged=true gachaStateColdUnchanged=true revision="..revision.." wireResendClaimed=false")
end
