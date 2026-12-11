return function(result,u)
 local mon=assert(_G.codexPhysicsMonitor);local count,captured=mon.status();assert(captured)
 mon.world.step=mon.original;_G.codexPhysicsMonitor=nil
 local observer=assert(_G.codexMiniObserver)
 local p=result.store.load();assert(p.historicalMiniGames==nil and u.eq(p,observer.baseline))
 Net.Send=observer.original;Net.LuaMsgDispatcher=observer.dispatcher;_G.codexMiniObserver=nil
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 u.log('MINI_DIAGNOSTICS_FINISHED firstFailureCaptured=true observedFrames='..count..' originalStepRestored=true originalNetAndDispatcherRestored=true zeroCommittedHarvests=true allProfileFieldsEqualBaseline=true revision='..result.store.revision()..' noRewardGranted=true')
end
