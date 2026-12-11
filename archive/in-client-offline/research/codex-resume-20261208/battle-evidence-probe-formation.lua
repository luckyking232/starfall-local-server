return function(result,util)
 local w=assert(package.loaded.FormationWindow);local stage,scene
 for i=1,60 do local n,v=debug.getupvalue(w.ClickBattle,i);if n=="stageConfig" then stage=v elseif n=="sceneType" then scene=v end end
 util.log("originalFormationActualStage="..tostring(stage and stage.id).." scene="..tostring(scene).." cardCount="..w.GetEmbattledCardCount().." maxCount="..w.GetEmbattledCardMaxCount().." netChunk="..debug.getinfo(Net.Send).source)
end
