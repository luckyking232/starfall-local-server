local originalRequire = require
local path = CS.UnityEngine.Application.persistentDataPath
require = function(name)
  if name == "OfflineProfile" or name == "OfflineJson" then
    return assert(loadfile(path .. "/StarfallOffline/lua/" .. name .. ".lua"))()
  end
  return originalRequire(name)
end
CS.xasset.Assets.Updatable = false
CS.SDKManager.Instance.UseSDK = false
originalRequire("LoginMgr")
originalRequire("LoginData")
originalRequire("LoginService")
Json = originalRequire("Json")
local slot = assert(io.open(path .. "/StarfallOffline/profile-slot.txt", "r"))
assert(slot:read("a") == "dispatch-research", "refusing to alter a non-test profile")
slot:close()
local store = require("OfflineProfile").new_store("dispatch-research")
local profile = assert(store.load(), "missing isolated dispatch fixture")
assert(profile.testFixture and profile.testFixture.localSimulation == true, "missing test fixture marker")
assert(profile.actor.uin == 10001 and profile.actor.openId == "dispatch-research", "unexpected test actor")
local group = assert(profile.dispatch.groups[70073301], "missing unclaimed dispatch")
local start = assert(profile.processed_transactions["dispatch:StartDispatchInfoReq:7:87"], "missing original start receipt")
local originalOverStamp = start.result.groups[1].overStamp
assert(group.overStamp == originalOverStamp, "dispatch time was already changed")
assert(group.rewardId == 70075001 and group.isExtra == false, "unexpected original dispatch")
local duration = assert(TableData.GetConfig(70075001, "BaseDispatchReward").time * 60, "missing real dispatch duration")
assert(originalOverStamp - duration == start.settled_at, "original start did not preserve the real four-hour duration")
group.overStamp = os.time() - 1
profile.testFixture.timeAdvancedFrom = originalOverStamp
profile.testFixture.simulatedElapsedSeconds = duration
store.save(profile)
local result = assert(loadfile(path .. "/o.dispatch-production.lua"))()
LeanTween.delayedCall(15, function()
  ld("ExploreAFK", function()
    OpenWindow(WinResConfig.ExploreAFKWindow.name)
    local file = assert(io.open(path .. "/offline_dispatch_time_skip.txt", "w"))
    file:write("originalOverStamp=" .. tostring(originalOverStamp) .. " simulatedOverStamp=" .. tostring(group.overStamp)
      .. " duration=" .. tostring(duration) .. " productionClock=" .. tostring(os.time()) .. "\n")
    file:close()
  end)
end)
return result
