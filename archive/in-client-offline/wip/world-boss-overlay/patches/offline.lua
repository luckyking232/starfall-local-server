local originalRequire = require
local root = CS.UnityEngine.Application.persistentDataPath .. "/StarfallOffline/lua/"
local modules = {
  OfflineBootstrap = true,
  OfflineProfile = true,
  OfflineJson = true,
  OfflineBattle = true,
  OfflineBattleFixture = true,
  OfflineBattleSupport = true,
  OfflineArena = true,
  OfflineArenaUI = true,
  OfflineArenaTransport = true,
  OfflineArenaSolver = true,
  OfflineArenaModules = true,
  OfflineWorldBoss = true,
  OfflineWorldBossUI = true,
  OfflineArchive = true,
  OfflineTeam = true,
  OfflineGrowth = true,
  OfflineTime = true,
  OfflineEnergy = true,
  OfflineShop = true,
  OfflinePurchase = true,
  OfflineBenefits = true,
  OfflineTasks = true,
  OfflineBadges = true,
  OfflineProgress = true,
  OfflineGacha = true,
  OfflineSupplies = true,
  OfflineGuild = true,
  OfflineExpedition = true,
  OfflineExploration = true,
  OfflineFrost = true,
  OfflineDispatch = true,
  OfflineMail = true,
  OfflineActor = true,
  OfflineSeals = true,
  OfflineSealUI = true,
  OfflineBag = true,
  OfflineChapterRewards = true,
  OfflineCardCollection = true,
  OfflineMusicPreferences = true,
  OfflineHistoricalMini2 = true,
  OfflineHistoricalMini2UI = true,
  OfflineHistoricalMini2Physics = true,
  OfflineHistoricalMiniGame = true,
  OfflineHistoricalMiniGameUI = true,
  OfflineHistoricalMini1 = true,
  OfflineHistoricalMini1UI = true,
  OfflineHistoricalMarket = true,
  OfflineHistoricalMarketUI = true,
}

local sealUI
local historicalMenu
local historicalMarketConfirmation
local installArenaUI
local installWorldBossUI
local arenaWindows = {
  ArenaWindow = true, FormationWindow = true, AdventureWindow = true, CurrencyReturnWindow = true,
  ScheduleWindow = true, ArenaRankWindow = true, PlayerWindow = true, ArenaRecordWindow = true,
  FormationCardTipsWindow = true, ArenaRewardWindow = true, BattleFinishWindow = true,
}
local worldBossWindows = {
  WorldBossData = true, WorldBossWindow = true, FormationWindow = true, ScheduleWindow = true,
  RankingWindow = true, WorldBossRankRewardWindow = true,
}
require = function(name)
  if not modules[name] then
    if (arenaWindows[name] and installArenaUI) or (worldBossWindows[name] and installWorldBossUI) then
      local window = originalRequire(name)
      if arenaWindows[name] and installArenaUI then installArenaUI(name, window) end
      if worldBossWindows[name] and installWorldBossUI then installWorldBossUI(name, window) end
      return window
    end
    if name == "ActorInfoWindow" and historicalMenu then
      local window = originalRequire(name)
      historicalMenu(window)
      return window
    end
    if name == "ShopTokensTipsWindow" and historicalMarketConfirmation then
      local window = originalRequire(name)
      historicalMarketConfirmation(window)
      return window
    end
    if name ~= "SealWindow" then return originalRequire(name) end
    local window = originalRequire(name)
    sealUI = sealUI or require("OfflineSealUI")
    sealUI.install(window)
    return window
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
historicalMenu = result.installHistoricalMenu
if historicalMenu and package.loaded.ActorInfoWindow then historicalMenu(package.loaded.ActorInfoWindow) end
historicalMarketConfirmation = result.installHistoricalMarketConfirmation
if historicalMarketConfirmation and package.loaded.ShopTokensTipsWindow then
  historicalMarketConfirmation(package.loaded.ShopTokensTipsWindow)
end
installArenaUI = result.installArenaUI
if installArenaUI then
  for name in pairs(arenaWindows) do
    local window = package.loaded[name]
    if window then installArenaUI(name, window) end
  end
end
installWorldBossUI = result.installWorldBossUI
if installWorldBossUI then
  for name in pairs(worldBossWindows) do
    local window = package.loaded[name]
    if window then installWorldBossUI(name, window) end
  end
end
return result
