return function(_result, util)
  local function read(fn, key)
    assert(type(fn) == "function", key)
    for i = 1, 50 do
      local name, value = debug.getupvalue(fn, i)
      if name == key then return value end
      if name == nil then break end
    end
    error("upvalue unavailable: " .. key)
  end

  local window = assert(package.loaded.SealWindow)
  local ui = assert(read(window.OnInit, "uis"), "SealWindow is closed")
  local refresh = read(read(window.UpdateInfo, "SelectTab"), "RefreshMainSealPanel")
  local play = read(refresh, "PlayMainSealLevelUpAnimation")
  local index = read(refresh, "selectedTabIndex")
  local panel = ui.Main.SealRegion
  local bar = panel.LevelRegion.ExpProgressBar
  local transition = bar:GetTransition("up")
  local cache = SealData.GetEquippedSealsInfoByJob(SealData.GetSealJobConfigs()[index].job)
  local specificOk, specific = pcall(function()
    return GTween.GetTween(bar, CS.FairyGUI.TweenPropType.Progress) ~= nil
  end)
  local genericOk, generic = pcall(function() return GTween.IsTweening(bar) end)
  local durationOk, duration = pcall(function() return transition.totalDuration end)
  util.log(string.format(
    "sealTweenState cache=%s ui=%s bar=%s luaHandle=%s wait=%s nativeProgress=%s nativeAny=%s transition=%s transitionDuration=%s jobTab=%s main=%s subpanel=%s frame=%s",
    tostring(cache.bigSealLevel), bar:GetChild("LevelTxt").text, tostring(bar.value),
    tostring(read(play, "levelUpTweener") ~= nil), tostring(read(refresh, "waitMsg")),
    specificOk and tostring(specific) or "unavailable", genericOk and tostring(generic) or "unavailable",
    tostring(transition.playing), durationOk and tostring(duration) or "unavailable", tostring(index),
    tostring(ui.Main.c1Ctr.selectedIndex), tostring(panel.c1Ctr.selectedIndex), tostring(CS.UnityEngine.Time.frameCount)))
end
