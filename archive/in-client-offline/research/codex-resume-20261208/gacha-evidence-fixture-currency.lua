return function(result,util)
 local path=CS.UnityEngine.Application.persistentDataPath
 local f=assert(io.open(path.."/StarfallOffline/profile-slot.txt","r"));assert(f:read("a")=="seals-ui-research");f:close()
 assert(result.store.load().testFixture.localSimulation)
 local before=util.count(result.store.load(),21000001)
 local applied=result.store.settle_once("codex-fixture:gacha-ui-sufficient-currency-v1",function(p)
  require("OfflineBag").grant_permanent_item(p,{itemId=21000001,count=3000},os.time())
  p.itemsDirty=true;p.testFixture.gachaUiCurrency="3000 opal added only to exercise original frontend affordability; not an original economic reward"
  return {itemId=21000001,count=3000}
 end)
 local p=result.store.load();ActorData.SaveItemData({items=p.items,syncKey=p.itemSyncKey or 0})
 UIMgr:SendBroadcastMessage(WindowMsgEnum.Common.E_MSG_ITEM_CHANGE)
 util.log("gachaResearchFixtureCurrency applied="..tostring(applied).." opal="..before.."->"..util.count(p,21000001).." originalRewardClaimed=false revision="..result.store.revision())
end
