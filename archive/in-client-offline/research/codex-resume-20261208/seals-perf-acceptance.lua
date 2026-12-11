local path=CS.UnityEngine.Application.persistentDataPath
local f=assert(io.open(path.."/StarfallOffline/profile-slot.txt","r"));local slot=f:read("a");f:close();assert(slot=="seals-perf-baseline" or slot=="seals-perf-candidate" or slot=="seals-perf-candidate-clean")
local result=assert(loadfile(path.."/o.codex-approved.lua"))()
assert(result.store.load().testFixture.localSimulation)
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function log(s) local f=assert(io.open(path.."/offline_seals_ui_report.txt","a"));f:write(os.time().." "..s.."\n");f:close() end
local function count(p,id) local n=0;for _,r in ipairs(p.items) do if r.itemId==id then n=n+r.count end end;return n end
local function poll()
 local p=path.."/offline_seals_ui_command.lua";local f=io.open(p,"r")
 if f then local source=f:read("a");f:close();os.remove(p)
  local ok,err=xpcall(function() assert(load(source))()(result,{log=log,eq=eq,count=count}) end,debug.traceback)
  if not ok then log("COMMAND_ERROR "..err) end
 end
 LeanTween.delayedCall(.3,poll)
end
LeanTween.delayedCall(15,function()
 local ok,err=xpcall(function()
  ActorData.SaveOpenFeature({featureIds={FEATURE_ENUM.SEAL_EXPAND,FEATURE_ENUM.SEAL_EXPAND_AMPLIFY},openFeatureIds={FEATURE_ENUM.SEAL_EXPAND,FEATURE_ENUM.SEAL_EXPAND_AMPLIFY}})
  assert(debug.getinfo(Net.Send).source=="OfflineBootstrap","Net.Send is not bare production")
  ld("Seal",function() SealService.GetEquippedSealInfoReq(function()
   OpenWindow(WinResConfig.SealWindow.name)
   assert(package.loaded.SealWindow._offlineSealUI==true,"original seal UI adapter missing")
   log("status=PERF_READY module="..debug.getinfo(result.store.save).source.." adapter=true bareProductionNet=true session="..result.transactionSession)
   poll()
  end) end)
 end,debug.traceback)
 if not ok then log("ERROR "..err);error(err) end
end)
return result
