return function(result,util)
 local w=assert(package.loaded.FormationWindow);local u,params
 for i=1,60 do local n,v=debug.getupvalue(w.InitBtn,i);if n=="uis" then u=v elseif n=="formationParam" then params=v end end
 assert(u)
 local flag=EnterClampUtil.WhetherToEnter(FEATURE_ENUM.FORMATION_TIPS,false)
 util.log("formationReturn rootVisible="..tostring(u.Main.CurrencyReturn.root.visible).." tipsUnlock="..tostring(flag).." featureId="..tostring(FEATURE_ENUM.FORMATION_TIPS).." paramsStage="..tostring(params and params.stageId).." inBattle="..tostring(params and params.inBattle))
end
