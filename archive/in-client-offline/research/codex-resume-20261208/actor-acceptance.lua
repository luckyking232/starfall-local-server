local path=CS.UnityEngine.Application.persistentDataPath
local slot=assert(io.open(path.."/StarfallOffline/profile-slot.txt","r"))
assert(slot:read("a")=="actor-research","wrong research slot");slot:close()
local result=assert(loadfile(path.."/o.actor-base.lua"))()
assert(result.store.load().testFixture.localSimulation,"missing actor research fixture")
local actor=require("OfflineActor").new(result.store,result.transactionSession)
local function log(s)
 local f=assert(io.open(path.."/offline_actor_acceptance.txt","a"));f:write(tostring(os.time()).." "..s.."\n");f:close()
end
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function count(p,id)
 local n=0;for _,v in ipairs(p.items or {}) do if v.itemId==id then n=n+v.count end end;return n
end
local util={log=log,eq=eq,count=count}
local originalSend=Net.Send
local injected=false
Net.Send=function(name,msg,rspCallback,errorCallback,msgSequence,isResend)
 local before=result.store.load()
 local paid=name=="ChangeNameReq" and (before.actor.changeNameCount or 0)>0
 if paid and not injected then
  injected=true
  ActorService.SyncItemsReq()
  log("originalSyncItemsQueuedBeforePaidRename=true")
 end
 local sequence=msgSequence or Net.msgSequence
 local value=originalSend(name,msg,rspCallback,errorCallback,msgSequence,isResend)
 if actor.handlers[name] and name~="SyncItemsReq" then
  local current=result.store.load()
  local key="actor:"..name..":"..result.transactionSession..":"..sequence
  local receipt=current.processed_transactions and current.processed_transactions[key]
  if receipt then
   local revision=result.store.revision()
   local repeated=actor.handlers[name](msg,{sequence=sequence})
   assert(eq(current,result.store.load()),"actor replay changed profile: "..name)
   assert(revision==result.store.revision(),"actor replay wrote revision: "..name)
   assert(eq(repeated,receipt.result),"actor replay changed receipt: "..name)
   log("request="..name.." session="..result.transactionSession.." sequence="..sequence.." revision="..revision.." profileUnchanged=true receiptMatches=true")
   if name=="ChangeNameReq" then
    local cost=count(before,21000001)-count(current,21000001)
    assert(cost==(paid and 300 or 0),"rename cost mismatch")
    assert(current.actor.changeNameCount==before.actor.changeNameCount+1,"rename count mismatch")
    log("actualRenameCost="..cost.." changeNameCount="..current.actor.changeNameCount)
    LeanTween.delayedCall(.1,function()
     local p=result.store.load()
     assert(ActorData.GetName()==p.actor.name,"name cache did not refresh")
     assert(ActorData.GetItemCount(21000001)==count(p,21000001),"late sync rolled back balance")
     if paid then assert(ActorData.GetItemSyncKey()==p.itemSyncKey,"sync key mismatch") end
     log("nameVisibleWithoutRestart=true balanceMatches=true paid="..tostring(paid).." boundDiamonds="..count(p,21000001))
    end)
   end
  else log("NO_RECEIPT "..name) end
 end
 return value
end
local commandPath=path.."/offline_actor_command.lua"
local function poll()
 local f=io.open(commandPath,"r")
 if f then
  local source=f:read("a");f:close();os.remove(commandPath)
  local ok,err=xpcall(function()
   assert(result.store.load().testFixture.localSimulation,"lost research guard")
   local fn=assert(load(source,"actor-research-command"))()
   fn(result,util)
  end,debug.traceback)
  if not ok then log("COMMAND_ERROR "..tostring(err)) end
 end
 LeanTween.delayedCall(.3,poll)
end
LeanTween.delayedCall(15,function()
 local ok,err=xpcall(function()
  ActorService.GetSelfDetailInfoReq()
  log("originalPlayerWindowRequested version=8f54dcd")
  poll()
 end,debug.traceback)
 if not ok then log("ERROR "..tostring(err));error(err) end
end)
return result
