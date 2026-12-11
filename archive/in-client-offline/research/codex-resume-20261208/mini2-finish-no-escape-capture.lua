return function(result,u)
 local monitor=assert(codexSecondPhysicsMonitor);local row=assert(codexGuardAudit.worlds[monitor.world])
 assert(row.outsideSamples==0 and UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameSubmitWindow.name))
 monitor.artifact.completedWithoutEscape=true
 monitor.artifact.observedStats={inputs=row.inputs,solves=row.solves,micro=row.micro,inputTime=row.inputTime,solverTime=row.solverTime,minInput=row.minInput,minSolver=row.minSolver,maxSpeed=row.maxSpeed,outsideSamples=row.outsideSamples}
 monitor.flush()
 monitor.world.step=monitor.original
 u.log('MINI_SECOND_FAILURE_CAPTURE_CORRECTION thisCaptureWorld=3 completedNaturally788=true noObservedEscape=true firstOuterFrame=nil microInputs='..row.micro..' originalStepObserverRestored=true notTheEarlierUncapturedWorld2Event=true revision='..result.store.revision())
end
