local originalRequire = require
local root = CS.UnityEngine.Application.persistentDataPath .. "/StarfallOffline/lua/"
local modules = {
  OfflineBootstrap = true,
  OfflineProfile = true,
  OfflineBattle = true,
  OfflineBattleFixture = true,
  OfflineArchive = true,
  OfflineTeam = true,
  OfflineGrowth = true,
  OfflineTime = true,
  OfflineEnergy = true,
  OfflineShop = true,
  OfflineTasks = true,
  OfflineBadges = true,
  OfflineProgress = true,
  OfflineGacha = true,
  OfflineSupplies = true,
  OfflineGuild = true,
  OfflineExpedition = true,
}

require = function(name)
  if not modules[name] then
    return originalRequire(name)
  end
  local path = root .. name .. ".lua"
  local file, openError = io.open(path, "rb")
  if not file then
    error("无法读取离线模块 " .. path .. "：" .. tostring(openError))
  end
  local source = file:read("a")
  file:close()
  local chunk, loadError = load(source, name)
  if not chunk then
    error("无法编译离线模块 " .. path .. "：" .. tostring(loadError))
  end
  return chunk()
end

CS.xasset.Assets.Updatable = false
CS.SDKManager.Instance.UseSDK = false
originalRequire("LoginMgr")
originalRequire("LoginData")
originalRequire("LoginService")
print("[Offline] 外置 Lua 加载完成，更新与 SDK 登录已关闭")
local marker = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_started.txt", "w")
if marker then
  marker:write("external loader active\n")
  marker:close()
end
local ok, result = xpcall(function()
  return require("OfflineBootstrap")
end, debug.traceback)
if not ok then
  local file = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_boot_error.txt", "w")
  if file then
    file:write(tostring(result))
    file:close()
  end
  error(result)
end
local probe = io.open(CS.UnityEngine.Application.persistentDataPath .. "/StarfallOffline/expedition-probe", "rb")
if probe then
  probe:close()
  local originalEnterHome = ActorMgr.EnterHome
  ActorMgr.EnterHome = function(...)
    originalEnterHome(...)
    LeanTween.delayedCall(8, function()
      if WinResConfig.NoticeWindow and UIMgr:IsWindowOpen(WinResConfig.NoticeWindow.name) then
        UIMgr:CloseWindow(WinResConfig.NoticeWindow.name)
      end
      local ok, err = xpcall(function()
        ld("Expedition", function()
          OpenWindow(WinResConfig.ExpeditionWindow.name)
        end)
      end, debug.traceback)
      local file = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_expedition_probe.txt", "a")
      if file then
        file:write("open=" .. tostring(ok) .. " error=" .. tostring(err) .. " top=" .. tostring(UIMgr:GetTopWindow()) .. "\n")
        file:close()
      end
    end)
  end
end
return result
