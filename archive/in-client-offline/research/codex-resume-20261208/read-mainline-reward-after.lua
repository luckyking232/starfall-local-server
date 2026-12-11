return function(result,util)
 local scene=assert(AdventureData.GetSceneData(1))
 assert(scene.currentChapter==50000104 and scene.currentStage==50110401 and scene.rewardedChapter==50000103)
 local nextId=AdventureMgr.GetNextRewardedChapter(scene.rewardedChapter)
 local cfg=TableData.GetConfig(nextId,"BaseChapter")
 assert(nextId==50000104 and not AdventureData.IsStagePassed(cfg.chapter_reward_stage))
 local function read(fn,key) for i=1,40 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n==key then return v end end end
 local ui=assert(read(assert(package.loaded.PlotRewardWindow).UpdateInfo,"uis"))
 assert(ui.Main.PlotRewardTips.c1Ctr.selectedIndex==0)
 util.log("chapterClaimStable rewarded="..scene.rewardedChapter.." currentChapter="..scene.currentChapter.." nextChapter="..nextId.." nextLocked=true opal="..ActorData.GetItemCount(21000001).." gold="..ActorData.GetItemCount(21000003).." expItem="..ActorData.GetItemCount(21010001).." energy="..ActorData.GetItemCount(21000004))
end
