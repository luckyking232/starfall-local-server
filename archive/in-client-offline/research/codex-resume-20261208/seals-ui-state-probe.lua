return function(result,util)
 local function read(fn,key)
  for i=1,60 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n==key then return v end end
  error("missing original/adapted closure "..key)
 end
 local window=assert(package.loaded.SealWindow);assert(window._offlineSealUI)
 local active=read(read(window.UpdateInfo,"SelectTab"),"RefreshMainSealPanel")
 local original=read(read(active,"render"),"refresh")
 local play=read(read(original,"PlayMainSealLevelUpAnimation"),"play")
 local ui=assert(read(original,"uis"));local index=read(original,"selectedTabIndex")
 local job=SealData.GetSealJobConfigs()[index].job
 local cached=assert(SealData.GetEquippedSealsInfoByJob(job));local stored
 for _,r in ipairs(result.store.load().wearInfos) do if r.job==job then stored=r end end
 local same=util.eq(stored,cached)
 local bar=ui.Main.SealRegion.LevelRegion.ExpProgressBar
 local view=read(active,"view")
 local labels={}
 for i=0,ui.Main.AttributeList.numChildren-1 do
  local child=ui.Main.AttributeList:GetChildAt(i)
  local txt=child:GetChild("ValueTxt") or child:GetChild("NumberTxt")
  labels[#labels+1]=txt and txt.text or "unavailable"
 end
 util.log("sealUIState job="..job.." stored="..stored.bigSealLevel.." cache="..cached.bigSealLevel.." cacheMatches="..tostring(same).." ui="..bar:GetChild("LevelTxt").text.." quality="..cached.bigSealQuality.." bar="..bar.value.." luaHandle="..tostring(read(play,"levelUpTweener")~=nil).." native="..tostring(GTween.GetTween(bar,CS.FairyGUI.TweenPropType.Progress)~=nil).." transition="..tostring(bar:GetTransition("up").playing).." wait="..tostring(read(original,"waitMsg")).." check="..tostring(view and view.check~=nil).." attrs="..table.concat(labels,",").." frame="..CS.UnityEngine.Time.frameCount.." realtime="..CS.UnityEngine.Time.realtimeSinceStartup)
 if not same then for k,v in pairs(cached) do if not util.eq(v,stored[k]) then util.log("sealCacheMismatch "..k.." stored="..tostring(stored[k]).." cached="..tostring(v)) end end end
 util.log("sealInventory gold="..util.count(result.store.load(),21000003).." expMaterial="..util.count(result.store.load(),21000501).." lastRequestBytes="..tostring(result.lastRequest and #result.lastRequest))
end
