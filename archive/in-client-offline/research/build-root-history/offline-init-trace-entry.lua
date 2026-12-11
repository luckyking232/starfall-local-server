local originalRequire = require
local path = CS.UnityEngine.Application.persistentDataPath
local root = path .. "/StarfallOffline/lua/"
local function log(value)
  local file = io.open(path .. "/offline_init_trace.txt", "a")
  if file then
    file:write(tostring(value) .. " clock=" .. tostring(os.clock()) .. "\n")
    file:close()
  end
end
local modules = {
  OfflineBootstrap = true, OfflineProfile = true, OfflineJson = true,
  OfflineBattle = true, OfflineBattleFixture = true, OfflineArchive = true,
  OfflineTeam = true, OfflineGrowth = true, OfflineTime = true, OfflineEnergy = true,
  OfflineShop = true, OfflineTasks = true, OfflineBadges = true, OfflineProgress = true,
  OfflineGacha = true, OfflineSupplies = true, OfflineGuild = true,
  OfflineExpedition = true, OfflineExploration = true, OfflineMail = true,
}
require = function(name)
  if not modules[name] then return originalRequire(name) end
  local module = assert(loadfile(root .. name .. ".lua"))()
  if name == "OfflineProfile" then
    local newStore = module.new_store
    module.new_store = function(...)
      local store = newStore(...)
      local load = store.load
      store.load = function(...)
        log("profile-load-begin")
        local result = load(...)
        log("profile-load-end")
        return result
      end
      local save = store.save
      store.save = function(...)
        log("profile-save-begin")
        local result = save(...)
        log("profile-save-end")
        return result
      end
      return store
    end
  elseif name == "OfflineExpedition" or name == "OfflineExploration" or name == "OfflineMail" then
    local create = module.new
    module.new = function(...)
      local instance = create(...)
      local initialize = instance.initialize_profile
      instance.initialize_profile = function(...)
        log(name .. "-initialize-begin")
        local result = initialize(...)
        log(name .. "-initialize-end")
        return result
      end
      return instance
    end
  end
  return module
end
CS.xasset.Assets.Updatable = false
CS.SDKManager.Instance.UseSDK = false
originalRequire("LoginMgr")
originalRequire("LoginData")
originalRequire("LoginService")
log("entry")
local ok, result = xpcall(function() return require("OfflineBootstrap") end, debug.traceback)
log("bootstrap-status=" .. tostring(ok) .. " " .. tostring(err))
if not ok then error(result) end
return result
