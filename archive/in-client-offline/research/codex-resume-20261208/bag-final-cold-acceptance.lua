local path=CS.UnityEngine.Application.persistentDataPath
local result=assert(loadfile(path.."/o.bag-acceptance.lua"))()
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function log(s) local f=assert(io.open(path.."/offline_bag_final_cold_report.txt","a"));f:write(os.time().." "..s.."\n");f:close() end
LeanTween.delayedCall(14.5,function()
 local ok,err=xpcall(function()
  local expected=require("OfflineProfile").new_store("bag-final-expected").load()
  local before=result.store.load();local revision=result.store.revision()
  for _,key in ipairs({"actor","items","cardList","sceneInfos","chapters","teams","badges","wearInfos","battleResults","processed_battles"}) do assert(eq(before[key],expected[key]),"upgrade cold changed "..key) end
  local f=assert(io.open(path.."/offline_bag_final_replay_groups.json","r"));local data=require("OfflineJson").decode(f:read("a"));f:close()
  local count=0
  for _,group in ipairs(data.groups) do
   local factories={bag=require("OfflineBag").new(result.store,group.session,result.energy),chapterReward=require("OfflineChapterRewards").new(result.store,group.session),badge=require("OfflineBadges").new(result.store,group.session)}
   for _,r in ipairs(group.records) do if r.success then
    local prefix="bag"
    if r.name=="FetchSceneChapterRewardReq" then prefix="chapterReward" elseif r.name=="LevelupBadgeReq" then prefix="badge" end
    local key=prefix..":"..r.name..":"..group.session..":"..r.sequence
    assert(eq(factories[prefix].handlers[r.name](r.msg,{sequence=r.sequence}),assert(before.processed_transactions[key]).result),"changed upgrade receipt "..key)
    count=count+1
   end end
  end
  assert(count==9 and eq(before,result.store.load()) and revision==result.store.revision(),"upgrade cold replay wrote profile")
  local badge
  for _,r in ipairs(before.badges) do if r.badgeUid==800000000000000502 then badge=r end end
  assert(badge and badge.level==1 and badge.exp==190)
  log("status=OK version=6986cf6 oldSessions=85,86,87 newSession="..result.transactionSession.." replayCount="..count.." receiptMatches=true profileUnchanged=true businessFieldsUnchanged=true revision="..revision.." badgeLevel=1 badgeExp=190")
 end,debug.traceback)
 if not ok then log("ERROR "..err);error(err) end
end)
return result
