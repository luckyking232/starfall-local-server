return function(result,u)
 local p=result.store.load();local s=p.historicalMiniGames['70060502']['70441002']
 assert(s.miniDailyStat==ProtoEnum.TASK_STATE.REWARD and #s.records==2 and s.miniScore==2025 and s.miniDailyNum==2)
 assert(u.count(p,21001002)==100 and u.count(p,21010102)==148 and u.count(p,21000001)==3510)
 assert(ActorData.GetItemCount(21001002)==100)
 u.log('MINI_NATIVE_DAILY_CLAIMED wheat=100 material=148 opal=3510 dailyState=REWARD records=2 score=2025 inventoryCacheMatches=true revision='..result.store.revision())
 local function inspect(fn,name)for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==name then return v end end end
 local w=package.loaded.GetItemWindow
 if w then
  local ui=inspect(w.InitBtn,'uis')
  if ui then for _,name in ipairs({'SureBtn','CloseBtn','ReturnBtn'}) do local b=ui.Main[name];if b then local a=b:LocalToGlobal(Vector2.zero);u.log('MINI_REWARD_CONTROL name='..name..' x='..a.x..' y='..a.y..' width='..b.width..' height='..b.height) end end end
 end
 u.log('MINI_NATIVE_AFTER_DAILY top='..tostring(UIMgr:GetTopWindow()))
end
