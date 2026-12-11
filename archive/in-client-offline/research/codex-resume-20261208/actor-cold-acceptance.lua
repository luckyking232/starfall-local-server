local path=CS.UnityEngine.Application.persistentDataPath
local slot=assert(io.open(path.."/StarfallOffline/profile-slot.txt","r"));assert(slot:read("a")=="actor-research");slot:close()
local result=assert(loadfile(path.."/o.actor-base.lua"))()
assert(result.store.load().testFixture.localSimulation)
local function eq(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not eq(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function count(p,id) local n=0;for _,v in ipairs(p.items or {}) do if v.itemId==id then n=n+v.count end end;return n end
local function log(s) local f=assert(io.open(path.."/offline_actor_cold_report.txt","a"));f:write(tostring(os.time()).." "..s.."\n");f:close() end
local actor=require("OfflineActor").new(result.store,86)
LeanTween.delayedCall(15,function()
 local ok,err=xpcall(function()
  local p=result.store.load();local rev=result.store.revision()
  assert(p.actor.name=="CloudSky" and p.actor.birthday==101 and p.actor.changeNameCount==2)
  assert(eq(p.selfDetail.displayCards,{10000117,10000143,10000104}))
  assert(p.actor.actorHead.fashionId==12001401)
  assert(eq(p.actor.showFashionIds,{12001181,12001171}))
  assert(count(p,21000001)==290 and count(p,21000002)==134)
  assert(ActorData.GetName()==p.actor.name and ActorData.GetBirthday()==101)
  assert(eq(ActorData.GetActorInfo().actorHead,p.actor.actorHead))
  assert(eq(ActorData.GetActorInfo().showFashionIds,p.actor.showFashionIds))
  assert(ActorData.GetItemCount(21000001)==290)
  assert(PlayerPrefsUtil.GetInt(PLAYER_PREF_ENUM.ANNOUNCEMENT_ALWAYS_ENABLE,1)==0)
  assert(tonumber(Json.decode(p.settings).ANNOUNCEMENT_ALWAYS_ENABLE)==0)
  local cases={
   {"ChangeNameReq",82,{name="RiverSky"}},
   {"ChangeNameReq",89,{name="CloudSky"}},
   {"SetBirthdayReq",119,{birthday=101}},
   {"SetProfileDisplayCardsReq",158,{cardIds={10000117}}},
   {"SetProfileDisplayCardsReq",159,{cardIds={10000117,10000143}}},
   {"SetProfileDisplayCardsReq",160,{cardIds=p.selfDetail.displayCards}},
   {"ChangeHeadReq",173,{head=p.actor.actorHead}},
   {"SaveSettingsReq",239,{settings=p.settings,opType=5,value="0"}},
   {"SetCardFashionShowReq",282,{showFashionIds=p.actor.showFashionIds}}
  }
  for _,v in ipairs(cases) do
   local receipt=assert(p.processed_transactions["actor:"..v[1]..":86:"..v[2]])
   assert(eq(actor.handlers[v[1]](v[3],{sequence=v[2]}),receipt.result),"changed replay "..v[1])
  end
  assert(eq(p,result.store.load()) and rev==result.store.revision(),"cold replays wrote profile")
  log("status=OK version=8f54dcd oldSession=86 newSession="..result.transactionSession.." revision="..rev.." replayCount=9 profileUnchanged=true receiptsMatch=true runtimeName=true runtimeBirthday=true runtimeHead=true runtimeShowFashions=true announcement=0 boundDiamonds=290 premiumDiamonds=134")
  ActorService.GetSelfDetailInfoReq()
 end,debug.traceback)
 if not ok then log("ERROR "..tostring(err));error(err) end
end)
return result
