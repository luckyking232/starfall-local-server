return function(result,util)
 local p=result.store.load();local n=0
 for k,r in pairs(p.processed_transactions or {}) do if k:find("MonthCardDailyRewardReq",1,true) then n=n+1;util.log("studyMonthReceipt="..k) end end
 util.log("studyMonthState revision="..result.store.revision().." opal="..util.count(p,21000001).." medicine="..util.count(p,21110003).." monthReceipts="..n)
 local w=package.loaded.MonthGetWindow;local u
 if w then for i=1,30 do local name,v=debug.getupvalue(w.InitBtn,i);if name=="uis" then u=v end end end
 util.log("studyMonthVisible="..tostring(u~=nil).." controller="..tostring(u and u.Main.c1Ctr.selectedIndex))
end
