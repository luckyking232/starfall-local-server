return function(result,util)
 assert(debug.getinfo(Net.Send).source=="OfflineBootstrap")
 assert(not UIMgr:IsWindowOpen(WinResConfig.FormationWindow.name),"previous formation still open")
 local stage=TableData.GetConfig(50110102,"BaseStage");assert(not stage.drop_reward and not stage.drop_reward_activity)
 ld("Formation",function()
  FormationMgr.TryOpenFormationWindow({sceneType=1,stageId=50110102})
  util.log("knownMainlineControlRequested=true stage=50110102 expectedEnergyCost=5")
 end)
end
