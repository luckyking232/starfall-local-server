local path=CS.UnityEngine.Application.persistentDataPath
local f=assert(io.open(path.."/StarfallOffline/profile-slot.txt","r"));assert(f:read("a")=="seals-research");f:close()
local result=assert(loadfile(path.."/o.codex-approved.lua"))()
assert(result.store.load().testFixture.localSimulation)
local module=require("OfflineSeals")
local seals=module.new(result.store,result.transactionSession)
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function count(p,id) local n=0;for _,v in ipairs(p.items or {}) do if v.itemId==id then n=n+v.count end end;return n end
local function log(s) local f=assert(io.open(path.."/offline_seals_acceptance.txt","a"));f:write(tostring(os.time()).." "..s.."\n");f:close() end
local send=Net.Send
Net.Send=function(name,msg,cb,ec,sequence,resend)
 local seq=sequence or Net.msgSequence
 local before=result.store.load()
 local out=send(name,msg,cb,ec,sequence,resend)
 if seals.handlers[name] and name~="GetSealWearInfoReq" then
  local p=result.store.load();local key="seal:"..name..":"..result.transactionSession..":"..seq
  local receipt=(p.processed_transactions or {})[key]
  if receipt then
   local rev=result.store.revision()
   assert(eq(seals.handlers[name](msg,{sequence=seq}),receipt.result),"seal receipt mismatch")
   assert(eq(p,result.store.load()) and rev==result.store.revision(),"seal replay wrote profile")
   log("request="..name.." session="..result.transactionSession.." sequence="..seq.." revision="..rev.." profileUnchanged=true receiptMatches=true gold="..count(p,21000003).." source21171101="..count(p,21171101).." result21171102="..count(p,21171102))
   LeanTween.delayedCall(.15,function()
    local current=result.store.load()
    for _,row in ipairs(current.wearInfos) do
     assert(eq(SealData.GetEquippedSealsInfoByJob(row.job),row),"seal runtime cache mismatch")
    end
    local a,b=module.battle_fields(current)
    log("originalSealDataRefreshed=true request="..name.." allSealIds="..table.concat(a,",").." big="..table.concat(b,","))
   end)
  else
   assert(eq(before,p),"rejected seal request changed profile")
   log("rejected="..name.." profileUnchanged=true")
  end
 end
 return out
end
local function poll()
 local p=path.."/offline_seals_command.lua"
 local f=io.open(p,"r")
 if f then
  local text=f:read("a");f:close();os.remove(p)
  local ok,err=xpcall(function() assert(result.store.load().testFixture.localSimulation);assert(load(text))()(result,{log=log,eq=eq,count=count}) end,debug.traceback)
  if not ok then log("COMMAND_ERROR "..err) end
 end
 LeanTween.delayedCall(.3,poll)
end
LeanTween.delayedCall(15,function()
 local ok,err=xpcall(function()
  ld("Seal",function() SealService.GetEquippedSealInfoReq(function() OpenWindow(WinResConfig.SealWindow.name);log("openedOriginalSealWindow version=9332ac6");poll() end) end)
 end,debug.traceback)
 if not ok then log("ERROR "..err);error(err) end
end)
return result
