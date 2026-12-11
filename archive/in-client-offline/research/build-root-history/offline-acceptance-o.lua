local originalRequire = require
local root = CS.UnityEngine.Application.persistentDataPath .. "/StarfallOffline/lua/"
local modules = {
  OfflineBootstrap = true,
  OfflineProfile = true,
  OfflineBattle = true,
  OfflineBattleFixture = true,
  OfflineArchive = true,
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
local offline = result
local accepted, acceptanceError = xpcall(function()
  local profile = offline.store.load()
  local seqId = assert(profile.nextBattleSeqId - 1, "missing battle sequence")
  local original = profile.battleResults[tostring(seqId)] or profile.battleResults[seqId]
  assert(original, "battle result was not restored")
  assert(original.stageId == 50110102, "unexpected battle stage")
  assert(original.firstPass == true, "first pass was not restored")
  assert(original.battleData.totalFrame == 186, "unexpected battle frames")
  assert(original.battleData.unitDamage[1].damage == 962, "unexpected player damage")
  local function itemCount(target, itemId)
    for _, item in ipairs(target.items or {}) do
      if item.itemId == itemId then
        return item.count or 0
      end
    end
    return 0
  end
  local function battleCount(target)
    local count = 0
    for _ in pairs(target.processed_battles or {}) do
      count = count + 1
    end
    return count
  end
  local before = {
    stamina = itemCount(profile, 21000004),
    currency = itemCount(profile, 21000001),
    exp = profile.actor.exp,
    level = profile.actor.level,
    stage = profile.sceneInfos[1].currentStage,
    battles = battleCount(profile),
  }
  assert(before.stamina == 95, "prepare stamina was not restored")
  assert(before.currency == 200, "first reward was not restored")
  assert(before.stage == 50110103, "next stage was not restored")
  assert(before.battles == 1, "battle transaction missing")
  local repeated = offline.battle.handlers.ChallengeStageReq({
    seqId = seqId,
    stageId = original.stageId,
    sceneType = original.sceneType,
    win = original.win,
    battleData = original.battleData,
  })
  local after = offline.store.load()
  assert(repeated.firstPass == true, "repeat lost original first pass")
  assert(repeated.battleData.totalFrame == 186, "repeat lost battle data")
  assert(#repeated.FirstItemDrops == #original.FirstItemDrops, "repeat changed original drops")
  assert(itemCount(after, 21000004) == before.stamina, "repeat consumed stamina")
  assert(itemCount(after, 21000001) == before.currency, "repeat granted currency")
  assert(after.actor.exp == before.exp and after.actor.level == before.level, "repeat changed actor progression")
  assert(after.sceneInfos[1].currentStage == before.stage, "repeat changed stage")
  assert(battleCount(after) == before.battles, "repeat settled transaction twice")
  assert(after.sceneInfos[2].sceneType == 2, "other scene was lost")
  return "status=OK\ntotalFrame=186\ndamage=962\nrepeat_no_changes=true\nstamina=95\ncurrentStage=50110103\n"
end, debug.traceback)
local report = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_battle_acceptance.txt", "w")
if report then
  report:write(accepted and acceptanceError or ("status=FAIL\n" .. tostring(acceptanceError)))
  report:close()
end
if not accepted then
  error(acceptanceError)
end
return offline
