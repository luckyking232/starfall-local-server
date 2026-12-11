local path=CS.UnityEngine.Application.persistentDataPath
local result=assert(loadfile(path.."/o.bag-acceptance.lua"))()
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function log(s) local f=assert(io.open(path.."/offline_bag_cold_report.txt","a"));f:write(os.time().." "..s.."\n");f:close() end
LeanTween.delayedCall(14.5,function()
 local ok,err=xpcall(function()
  local expected=require("OfflineProfile").new_store("bag-cold-expected").load()
  local before=result.store.load();local revision=result.store.revision()
  for _,key in ipairs({"actor","items","cardList","sceneInfos","chapters","teams","badges","wearInfos","battleResults","processed_battles"}) do assert(eq(before[key],expected[key]),"cold changed "..key) end
  local f=assert(io.open(path.."/offline_bag_replay_requests.json","r"));local old=require("OfflineJson").decode(f:read("a"));f:close()
  local bag=require("OfflineBag").new(result.store,old.session,result.energy)
  local chapter=require("OfflineChapterRewards").new(result.store,old.session)
  local count=0
  for _,r in ipairs(old.records) do if r.success then
   local instance,prefix=bag,"bag"
   if r.name=="FetchSceneChapterRewardReq" then instance,prefix=chapter,"chapterReward" end
   local key=prefix..":"..r.name..":"..old.session..":"..r.sequence
   assert(eq(instance.handlers[r.name](r.msg,{sequence=r.sequence}),assert(before.processed_transactions[key]).result),"changed cold receipt "..key)
   count=count+1
  end end
  assert(count==6 and eq(before,result.store.load()) and revision==result.store.revision(),"cold replays wrote profile")
  log("status=OK version=6be876c oldSession="..old.session.." newSession="..result.transactionSession.." replayCount="..count.." receiptMatches=true profileUnchanged=true businessFieldsUnchanged=true revision="..revision)
 end,debug.traceback)
 if not ok then log("ERROR "..err);error(err) end
end)
return result
