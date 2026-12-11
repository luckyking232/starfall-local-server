return function(result,util)
 local w=assert(package.loaded.SealWindow)
 local seen,active=false,nil
 for i=1,30 do local n,v=debug.getupvalue(w.InitBtn,i);if n=="uis" then seen=true;active=v end end
 assert(seen and active==nil,"native return did not close SealWindow")
 assert(debug.getinfo(Net.Send).source=="OfflineBootstrap")
 util.log("nativeSealReturnClosed=true unrelatedMonthRewardUnclaimed=true")
 SealService.GetEquippedSealInfoReq(function()
  OpenWindow(WinResConfig.SealWindow.name)
  util.log("originalSealWindowReopened=true navigation=originalServiceAndWindow")
 end)
end
