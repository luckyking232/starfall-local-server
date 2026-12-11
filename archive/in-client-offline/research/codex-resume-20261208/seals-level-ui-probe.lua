return function(result,util)
local ui
for i=1,30 do local n,v=debug.getupvalue(package.loaded.SealWindow.OnInit,i);if not n then break end;if n=="uis" then ui=v end end
assert(ui)
local row=SealData.GetEquippedSealsInfoByJob(1)
util.log("stableGrowthProbe stored="..result.store.load().wearInfos[1].bigSealLevel.." cache="..row.bigSealLevel.." ui="..ui.Main.SealRegion.LevelRegion.ExpProgressBar:GetChild("LevelTxt").text.." gold="..ActorData.GetItemCount(21000003).." frames="..CS.UnityEngine.Time.frameCount.." focused="..tostring(CS.UnityEngine.Application.isFocused))
end
