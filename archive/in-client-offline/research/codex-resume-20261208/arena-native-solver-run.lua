return function(result,u)
 assert(not codexArenaNative and not codexMini1Calibration)
 assert(UIMgr:GetTopWindow()==WinResConfig.HomeWindow.name and debug.getinfo(Net.Send).source=='OfflineBootstrap')
 local base=CS.UnityEngine.Application.persistentDataPath
 local function read(p)local f=assert(io.open(p,'rb'));local b=f:read('a');f:close();return b end
 local function write(p,b)local f=assert(io.open(base..'/'..p,'wb'));f:write(b);f:close()end
 assert(read(base..'/StarfallOffline/profile-slot.txt')=='mini1-ui-calibration')
 local profilePath=base..'/StarfallOffline/mini1-ui-calibration/profile.json'
 local now=function()return CS.UnityEngine.Time.realtimeSinceStartup end
 local o={beforeRaw=read(profilePath),beforeRevision=result.store.revision(),beforeKB=collectgarbage('count'),peakKB=0,idleGaps={},stepGaps={},stepSeconds={},lastTime=now(),idleFrames=0,done=false}
 codexArenaNative=o
 local folder=base..'/arena-solver-research/e608c337b335'
 local function finish(state,problem)
  o.done=true;UpdateManager.RemoveUpdateHandler(o.watch)
  if problem and o.runner then pcall(o.runner.cancel,'native diagnostic error') end
  local summary={sourceCommit='e608c337b335c7a2bfabae6f3fe11d72d90062ce',runtimeVersion=_VERSION,status=problem and 'failed' or state.status,error=problem or state.error,reports=state.reports,liveGlobalsUnchanged=state.liveGlobalsUnchanged,
   wholeProfileBytesUnchanged=read(profilePath)==o.beforeRaw,revisionUnchanged=result.store.revision()==o.beforeRevision,originalTopUnchanged=UIMgr:GetTopWindow()==WinResConfig.HomeWindow.name,bareProductionNet=debug.getinfo(Net.Send).source=='OfflineBootstrap',
   wholeVMBeforeKB=o.beforeKB,wholeVMSampledPeakKB=o.peakKB,wholeVMAfterKB=collectgarbage('count'),idleFrameGaps=o.idleGaps,solverFrameGaps=o.stepGaps,runnerStepSeconds=o.stepSeconds,runnerConstructionSeconds=o.constructionSeconds,elapsedSeconds=o.began and now()-o.began or 0,revision=result.store.revision()}
  o.summary=summary
  if not problem and state.status=='complete' then
   for i=1,2 do local complete,wire=o.runner.result(i);assert(complete and wire)
    write('offline_arena_native_case'..i..'.pb',wire)
   end
  end
  write('offline_arena_native_summary.json',Json.encode(summary))
  u.log('ARENA_NATIVE_SOLVER '..Json.encode(summary))
  assert(not problem and state.status=='complete' and summary.wholeProfileBytesUnchanged and summary.revisionUnchanged and summary.originalTopUnchanged and summary.bareProductionNet)
 end
 o.watch=function()
  if o.done then return end
  local start=now();local gap=start-o.lastTime;o.lastTime=start
  local ok,err=xpcall(function()
   o.peakKB=math.max(o.peakKB,collectgarbage('count'))
   if o.idleFrames<45 then o.idleFrames=o.idleFrames+1;o.idleGaps[#o.idleGaps+1]=gap;return end
   if not o.runner then
    o.began=now()
    o.runner=assert(loadfile(folder..'/native_runner.lua'))()({lua_dir=folder,asset_dir=base..'/arena-solver-research/native-assets/134405862109014364',clock=now,codec=assert(package.loaded.pb)})
    o.constructionSeconds=now()-o.began
    u.log('ARENA_NATIVE_SOLVER_STARTED source=e608c33 originalPhysicalAssets=true idleFrames=45 runnerConstructionSeconds='..o.constructionSeconds)
    return
   end
   o.stepGaps[#o.stepGaps+1]=gap
   local state=o.runner.step();o.stepSeconds[#o.stepSeconds+1]=now()-start
   if state.status~='pending' then finish(state) end
  end,debug.traceback)
  if not ok and not o.done then finish({status='failed'},err)
  elseif not ok then u.log('ARENA_NATIVE_FINAL_ASSERT '..tostring(err)) end
 end
 UpdateManager.AddUpdateHandler(o.watch)
 u.log('ARENA_NATIVE_SOLVER_ARMED source=e608c33 noForcedBattleWindow=true profileRevision='..o.beforeRevision)
end
