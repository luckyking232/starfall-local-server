return function(result,util)
 local file=CS.UnityEngine.Application.persistentDataPath.."/StarfallOffline/seals-ui-research/profile.json"
 local before=CS.System.IO.File.ReadAllText(file)
 local w=assert(package.loaded.MonthGetWindow);local u
 for i=1,30 do local n,v=debug.getupvalue(w.InitBtn,i);if n=="uis" then u=v end end
 assert(u,"month popup not present")
 util.log("studyNavigationMonthController="..u.Main.c1Ctr.selectedIndex.." awardAlreadyPersisted=true normalMonthFlowNotAcceptedByThisCase=true")
 u.Main.CloseBtn.onClick:Call()
 assert(before==CS.System.IO.File.ReadAllText(file),"closing original month popup wrote profile")
 util.log("studyOriginalMonthCloseHandlerCalled=true profileBytesUnchanged=true")
end
