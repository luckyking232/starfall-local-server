return function(result,util)
 assert(debug.getinfo(Net.Send).source=="OfflineBootstrap")
 local path=CS.UnityEngine.Application.persistentDataPath
 local f=assert(io.open(path.."/offline_battle_control_ChallengeStageReq.pb","rb"));local raw=f:read("a");f:close()
 local msg=require("pb").decode("ChallengeStageReq",raw);assert(msg.stageId==50110102 and msg.win)
 local b=msg.battleData;local damage=0;local rows=0
 for _,r in ipairs(b.unitDamage or {}) do if r.camp==1 then damage=damage+(r.damage or 0);rows=rows+1 end end
 local left=b.initData.actorLeft;local keys={};for k in pairs(left) do keys[#keys+1]=k end;table.sort(keys)
 util.log("nativeMainlineRecordDecoded=true frames="..b.totalFrame.." kills="..b.killMobCount.." friendlyDamage="..damage.." friendlyRows="..rows.." actorLeftKeys="..table.concat(keys,","))
 util.log("nativeMainlineBalances energy="..util.count(result.store.load(),21000004).." opal="..util.count(result.store.load(),21000001).." gold="..util.count(result.store.load(),21000003).." revision="..result.store.revision())
end
