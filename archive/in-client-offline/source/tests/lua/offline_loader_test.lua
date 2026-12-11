local root = arg[1]
local closed = {}
local writes = {}
local files = {
  ["/mem/StarfallOffline/lua/OfflineBootstrap.lua"] = [[
    return {ready = true, installHistoricalMenu = function(window) window.historicalMenu = true end,
      installHistoricalMarketConfirmation = function(window) window.marketConfirmation = true end}
  ]],
  ["/mem/StarfallOffline/lua/OfflineBattle.lua"] = "return {battle = true}",
}

io.open = function(path, mode)
  if mode == "w" then
    return {
      write = function(_self, text) writes[path] = (writes[path] or "") .. text end,
      close = function(_self) closed[path] = (closed[path] or 0) + 1 end,
    }
  end
  local content = files[path]
  if not content then return nil end
  return {
    read = function(_self, _format) return content end,
    close = function(_self) closed[path] = (closed[path] or 0) + 1 end,
  }
end

CS = {
  xasset = {Assets = {Updatable = true}},
  SDKManager = {Instance = {UseSDK = true}},
  UnityEngine = {Application = {persistentDataPath = "/mem"}},
}

local originalRequire = require
local fallback = {}
local sealWindow = {}
local actorInfoWindow = {}
local shopConfirmWindow = {}
require = function(name)
  table.insert(fallback, name)
  if name == "SealWindow" then return sealWindow end
  if name == "ActorInfoWindow" then return actorInfoWindow end
  if name == "ShopTokensTipsWindow" then return shopConfirmWindow end
  return {fallback = name}
end

local bootstrap = dofile(root .. "/patches/offline.lua")
assert(bootstrap.ready == true, "external bootstrap did not execute")
assert(CS.xasset.Assets.Updatable == false, "updatable was not disabled")
assert(CS.SDKManager.Instance.UseSDK == false, "SDK login was not disabled")
assert(writes["/mem/offline_started.txt"] == "external loader active\n", "missing execution marker")
assert(closed["/mem/offline_started.txt"] == 1, "marker file was not closed")
assert(closed["/mem/StarfallOffline/lua/OfflineBootstrap.lua"] == 1, "bootstrap file was not closed")
assert(table.concat(fallback, ",") == "LoginMgr,LoginData,LoginService", "original login modules did not use original loader")

local battle = require("OfflineBattle")
assert(battle.battle == true, "second offline module did not execute")
assert(closed["/mem/StarfallOffline/lua/OfflineBattle.lua"] == 1, "battle file was not closed")
files["/mem/StarfallOffline/lua/OfflineArchive.lua"] = "return {archive = true}"
local archive = require("OfflineArchive")
assert(archive.archive == true, "archive module did not execute")
assert(closed["/mem/StarfallOffline/lua/OfflineArchive.lua"] == 1, "archive file was not closed")
files["/mem/StarfallOffline/lua/OfflineActor.lua"] = "return {actor = true}"
assert(require("OfflineActor").actor == true, "actor module uses the external loader")
files["/mem/StarfallOffline/lua/OfflineSeals.lua"] = "return {seals = true}"
assert(require("OfflineSeals").seals == true, "seals module uses the external loader")
files["/mem/StarfallOffline/lua/OfflineChapterRewards.lua"] = "return {chapterRewards = true}"
assert(require("OfflineChapterRewards").chapterRewards == true, "chapter rewards module uses the external loader")
files["/mem/StarfallOffline/lua/OfflineCardCollection.lua"] = "return {collection = true}"
assert(require("OfflineCardCollection").collection == true, "card collection module uses the external loader")
files["/mem/StarfallOffline/lua/OfflineMusicPreferences.lua"] = "return {music = true}"
assert(require("OfflineMusicPreferences").music == true, "music preferences module uses the external loader")
files["/mem/StarfallOffline/lua/OfflineHistoricalMini2.lua"] = "return {history = true}"
files["/mem/StarfallOffline/lua/OfflineHistoricalMini2UI.lua"] = "return {historyUI = true}"
files["/mem/StarfallOffline/lua/OfflineHistoricalMini2Physics.lua"] = "return {historyPhysics = true}"
assert(require("OfflineHistoricalMini2").history == true, "historical game module uses the external loader")
assert(require("OfflineHistoricalMini2UI").historyUI == true, "historical game UI uses the external loader")
assert(require("OfflineHistoricalMini2Physics").historyPhysics == true, "history physics uses the external loader")
for _, name in ipairs({"OfflineHistoricalMini1", "OfflineHistoricalMini1UI", "OfflineHistoricalMiniGame",
    "OfflineHistoricalMiniGameUI", "OfflineHistoricalMarket", "OfflineHistoricalMarketUI"}) do
  files["/mem/StarfallOffline/lua/" .. name .. ".lua"] = "return {}"
  assert(require(name) ~= require(name), "external historical module reloads " .. name)
end
assert(#fallback == 3, "offline module leaked into fallback")

files["/mem/StarfallOffline/lua/OfflineSealUI.lua"] = [[
  return {install = function(window) window.installed = true end}
]]
assert(require("SealWindow") == sealWindow, "seal hook did not return the original window")
assert(sealWindow.installed == true, "original seal window did not get the offline hook")
assert(require("ActorInfoWindow") == actorInfoWindow, "history hook returns original settings window")
assert(actorInfoWindow.historicalMenu == true, "original settings window did not get the history entry hook")
assert(require("ShopTokensTipsWindow") == shopConfirmWindow, "confirmation hook returns the original shared window")
assert(shopConfirmWindow.marketConfirmation == true, "original shared confirmation is protected before any history visit")

local original = require("LoginMgr")
assert(original.fallback == "LoginMgr", "original module did not fall back")
assert(fallback[1] == "LoginMgr", "fallback was not original require")

local ok, err = pcall(require, "OfflineProfile")
assert(ok == false, "missing offline file must not silently fall back")
assert(tostring(err):find("OfflineProfile.lua", 1, true), "missing file error lacks path")

files["/mem/StarfallOffline/lua/OfflineBootstrap.lua"] = "error('seed-test-failure')"
local bootOk = pcall(dofile, root .. "/patches/offline.lua")
assert(bootOk == false, "bootstrap failure must remain visible")
assert(writes["/mem/offline_boot_error.txt"]:find("seed-test-failure", 1, true), "bootstrap error must be recorded")

print("OFFLINE_EXTERNAL_LOADER_OK")
