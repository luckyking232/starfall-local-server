local path=CS.UnityEngine.Application.persistentDataPath
local result=assert(loadfile(path.."/o.seals-ui-acceptance.lua"))()
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function log(s) local f=assert(io.open(path.."/offline_seals_ui_cold_report.txt","a"));f:write(os.time().." "..s.."\n");f:close() end
LeanTween.delayedCall(14.5,function()
 local ok,err=xpcall(function()
  local expected=require("OfflineProfile").new_store("seals-ui-cold-expected").load()
  local before=result.store.load();local revision=result.store.revision()
  local profilePath=path.."/StarfallOffline/seals-ui-research/profile.json"
  local bytes=CS.System.IO.File.ReadAllText(profilePath)
  for _,key in ipairs({"actor","items","cardList","sceneInfos","chapters","teams","badges","wearInfos","battleResults","processed_battles"}) do assert(eq(before[key],expected[key]),"seal UI cold changed "..key) end
  local factories={};local count=0
  for key,receipt in pairs(before.processed_transactions or {}) do
   local name,session,sequence=key:match("^seal:([^:]+):(%d+):(%d+)$")
   if name then
    assert(name=="SealBigLevelupReq" or name=="SealBigQualityUpReq","unexpected receipt "..key)
    session=tonumber(session);sequence=tonumber(sequence)
    factories[session]=factories[session] or require("OfflineSeals").new(result.store,session)
    assert(eq(factories[session].handlers[name]({job=receipt.result.info.job},{sequence=sequence}),receipt.result),"changed seal UI receipt "..key)
    count=count+1
   end
  end
  assert(count==30,"unexpected seal UI receipt count "..count)
  assert(eq(before,result.store.load()) and revision==result.store.revision() and bytes==CS.System.IO.File.ReadAllText(profilePath),"seal UI cold replay wrote profile")
  local w=before.wearInfos[1];assert(w.job==1 and w.bigSealLevel==30 and w.bigSealQuality==1)
  assert(debug.getinfo(Net.Send).source=="OfflineBootstrap")
  log("status=OK version=8e68636 oldSession=85 newSession="..result.transactionSession.." replayCount="..count.." receiptMatches=true profileBytesUnchanged=true businessFieldsUnchanged=true revision="..revision.." level=30 quality=1 bareProductionNet=true")
 end,debug.traceback)
 if not ok then log("ERROR "..err);error(err) end
end)
return result
