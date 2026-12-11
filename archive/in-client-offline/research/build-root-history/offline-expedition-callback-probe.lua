local path = CS.UnityEngine.Application.persistentDataPath
local function log(value)
  local file = io.open(path .. "/offline_expedition_probe.txt", "a")
  if file then
    file:write(tostring(value) .. "\n")
    file:close()
  end
end
log("probe-enter")
local originalEnterHome = ActorMgr.EnterHome
ActorMgr.EnterHome = function(...)
  log("home-fired")
  originalEnterHome(...)
  LeanTween.delayedCall(8, function()
    log("timer-fired top=" .. tostring(UIMgr:GetTopWindow()))
    if WinResConfig.NoticeWindow and UIMgr:IsWindowOpen(WinResConfig.NoticeWindow.name) then
      UIMgr:CloseWindow(WinResConfig.NoticeWindow.name)
    end
    local ok, err = xpcall(function()
      ld("Expedition", function()
        OpenWindow(WinResConfig.ExpeditionWindow.name)
      end)
    end, debug.traceback)
    log("open=" .. tostring(ok) .. " error=" .. tostring(err))
  end)
end
