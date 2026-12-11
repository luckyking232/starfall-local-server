local path=CS.UnityEngine.Application.persistentDataPath
local f=assert(io.open(path.."/StarfallOffline/profile-slot.txt","r"));assert(f:read("a")=="bag-research");f:close()
local result=assert(loadfile(path.."/o.codex-approved.lua"))()
assert(result.store.load().testFixture.localSimulation)
local Json={decode=require("OfflineJson").decode,encode=_G.Json.encode}
local function captureCopy(value)
 if type(value)~="table" then return value end
 local r={}
 for k,v in pairs(value) do r[type(k)=="number" and tostring(k) or k]=captureCopy(v) end
 return r
end
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function log(s) local f=assert(io.open(path.."/offline_bag_report.txt","a"));f:write(os.time().." "..s.."\n");f:close() end
local function count(p,id) local n=0;for _,r in ipairs(p.items) do if r.itemId==id then n=n+r.count end end;return n end
local captures={session=result.transactionSession,records={}}
local factories={
 UseItemReq={prefix="bag",instance=require("OfflineBag").new(result.store,result.transactionSession,result.energy)},
 BatchUseItemsReq={prefix="bag",instance=require("OfflineBag").new(result.store,result.transactionSession,result.energy)},
 SaleItemReq={prefix="bag",instance=require("OfflineBag").new(result.store,result.transactionSession,result.energy)},
 FetchSceneChapterRewardReq={prefix="chapterReward",instance=require("OfflineChapterRewards").new(result.store,result.transactionSession)},
 LevelupBadgeReq={prefix="badge",instance=result.badges},
}
local function writeCaptures()
 local f=assert(io.open(path.."/offline_bag_requests.json","w"));f:write(Json.encode(captures));f:close()
end
local send=Net.Send
Net.Send=function(name,msg,callback,errorCallback,sequence,isResend)
 local factory=factories[name]
 if not factory then return send(name,msg,callback,errorCallback,sequence,isResend) end
 local seq=sequence or Net.msgSequence
 local before=result.store.load();local rev=result.store.revision()
 local r={name=name,msg=captureCopy(msg),sequence=seq}
 captures.records[#captures.records+1]=r;writeCaptures()
 return send(name,msg,function(response)
  local after=result.store.load();local afterRev=result.store.revision()
  local key=factory.prefix..":"..name..":"..result.transactionSession..":"..seq
  local receipt=assert(after.processed_transactions[key],"UI success missing receipt "..key)
  assert(eq(factory.instance.handlers[name](msg,{sequence=seq}),receipt.result),"replay result changed")
  assert(eq(after,result.store.load()) and afterRev==result.store.revision(),"replay wrote profile")
  r.success=true;writeCaptures()
  local details={}
  for _,id in ipairs({21000001,21000002,21000003,21000004,21000201,21090502,21090102,21100001,21173105,21173205,21173305,21000301,21000302}) do
   local a,b=count(before,id),count(after,id)
   if a~=b then details[#details+1]=id..":"..a.."->"..b end
  end
  log(name.." sequence="..seq.." revision="..afterRev.." receiptMatches=true profileUnchangedOnReplay=true delta="..table.concat(details,",").." runtimeOpal="..ActorData.GetItemCount(21000001).." runtimeEnergy="..ActorData.GetItemCount(21000004))
  if callback then callback(response) end
 end,function(response)
  local same=eq(before,result.store.load()) and rev==result.store.revision()
  log(name.." sequence="..seq.." rejected=true profileUnchanged="..tostring(same))
  assert(same,"rejected UI request changed profile")
  if errorCallback then errorCallback(response) end
 end,sequence,isResend)
end
local function poll()
 local p=path.."/offline_bag_command.lua";local f=io.open(p,"r")
 if f then local source=f:read("a");f:close();os.remove(p)
  local ok,err=xpcall(function() assert(load(source))()(result,{log=log,eq=eq,count=count}) end,debug.traceback)
  if not ok then log("COMMAND_ERROR "..err) end
 end
 LeanTween.delayedCall(.3,poll)
end
LeanTween.delayedCall(15,function()
 local ok,err=xpcall(function()
  log("status=READY version=b68ed3a session="..result.transactionSession.." revision="..result.store.revision())
  ld("Bag",function() OpenWindow(WinResConfig.BagWindow.name);poll() end)
 end,debug.traceback)
 if not ok then log("ERROR "..err);error(err) end
end)
return result
