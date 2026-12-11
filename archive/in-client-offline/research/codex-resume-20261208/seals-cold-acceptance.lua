local path=CS.UnityEngine.Application.persistentDataPath
local f=assert(io.open(path.."/StarfallOffline/profile-slot.txt","r"));assert(f:read("a")=="seals-research");f:close()
local result=assert(loadfile(path.."/o.codex-approved.lua"))()
assert(result.store.load().testFixture.localSimulation)
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function log(s) local f=assert(io.open(path.."/offline_seals_cold_report.txt","a"));f:write(tostring(os.time()).." "..s.."\n");f:close() end
local function count(p,id) local n=0;for _,r in ipairs(p.items) do if r.itemId==id then n=n+r.count end end;return n end
local function poll()
 local p=path.."/offline_seals_command.lua";local f=io.open(p,"r")
 if f then local text=f:read("a");f:close();os.remove(p)
  local ok,err=xpcall(function() assert(load(text))()(result,{log=log,eq=eq,count=count}) end,debug.traceback)
  if not ok then log("COMMAND_ERROR "..err) end
 end
 LeanTween.delayedCall(.3,poll)
end
LeanTween.delayedCall(15,function()
 local ok,err=xpcall(function()
  local expected=assert(require("OfflineProfile").new_store("seals-cold-expected").load())
  local before=result.store.load();local revision=result.store.revision()
  for _,key in ipairs({"actor","items","cardList","sceneInfos","chapters","teams","wearInfos","battleResults","processed_battles"}) do assert(eq(before[key],expected[key]),"cold changed "..key) end
  local f=assert(io.open(path.."/offline_seals_replay_requests.json","r"));local data=require("OfflineJson").decode(f:read("a"));f:close()
  local seals=require("OfflineSeals").new(result.store,data.session)
  for _,r in ipairs(data.records) do
   local key="seal:"..r.name..":"..data.session..":"..r.sequence
   local original=assert(before.processed_transactions[key],"missing UI receipt")
   assert(eq(seals.handlers[r.name](r.msg,{sequence=r.sequence}),original.result),"changed cold receipt "..key)
  end
  assert(eq(before,result.store.load()) and revision==result.store.revision(),"cold replays wrote profile")
  local r=before.wearInfos[1];assert(r.job==1 and r.bigSealLevel==26 and r.bigSealQuality==1 and r.bigSealAddUpLevel==1)
  log("status=OK version=9332ac6 oldSession="..data.session.." newSession="..result.transactionSession.." replayCount="..#data.records.." profileUnchanged=true receiptMatches=true businessFieldsUnchanged=true revision="..revision.." level=26 quality=1 gold="..count(before,21000003).." expMaterial="..count(before,21000501))
  ActorData.SaveOpenFeature({featureIds={FEATURE_ENUM.SEAL_EXPAND,FEATURE_ENUM.SEAL_EXPAND_AMPLIFY},openFeatureIds={FEATURE_ENUM.SEAL_EXPAND,FEATURE_ENUM.SEAL_EXPAND_AMPLIFY}})
  ld("Seal",function() SealService.GetEquippedSealInfoReq(function() OpenWindow(WinResConfig.SealWindow.name);poll() end) end)
 end,debug.traceback)
 if not ok then log("ERROR "..err);error(err) end
end)
return result
