return function(result,util)
 assert(debug.getinfo(Net.Send).source=="OfflineBootstrap")
 assert(result.store.load().testFixture.localSimulation)
 ld("Formation",function()
  FormationMgr.TryOpenFormationWindow({sceneType=11,stageId=50130101})
  util.log("originalFormationRequested stage=50130101 scene=11 deferredDropGroup=22030101")
 end)
end
