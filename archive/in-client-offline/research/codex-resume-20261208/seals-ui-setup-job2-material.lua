return function(result,util)
 local p=result.store.load()
 assert(p.testFixture and p.testFixture.localSimulation and p.testFixture.purpose:find("seal UI timing",1,true))
 local module=require("OfflineBag")
 result.store.settle_once("codex-fixture:seal-ui-job2-materials",function(draft)
  module.grant_permanent_item(draft,{itemId=21000502,count=2000},os.time())
  draft.testFixture.extraJob2Material={itemId=21000502,count=2000,purpose="UI error callback test only, not original economic reward"}
  return {fixture=true,itemId=21000502,count=2000}
 end)
 local after=result.store.load()
 ActorData.SaveItemData({items=after.items,syncKey=after.itemSyncKey or 0})
 util.log("FIXTURE_ONLY addedJob2Material=21000502:2000 growthStateUnchanged=true revision="..result.store.revision())
 util.log("CORRECTION previous firstGrowthRejected guard observed original frontend material shortage; no backend first-growth request was sent in that attempt")
end
