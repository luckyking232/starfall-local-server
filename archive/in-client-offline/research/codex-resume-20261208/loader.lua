local path = CS.UnityEngine.Application.persistentDataPath
local slot = assert(io.open(path .. "/StarfallOffline/profile-slot.txt", "r"))
assert(slot:read("a") == "frost-research", "refusing to battle against a non-test profile")
slot:close()
local result = assert(loadfile(path .. "/o.frost-current.lua"))()
local function log(text)
  local file = assert(io.open(path .. "/offline_frost_probe.txt", "a"))
  file:write(tostring(os.time()) .. " " .. tostring(text) .. "\n")
  file:close()
end
local function guard(callback)
  return function()
    local ok, err = xpcall(callback, debug.traceback)
    if not ok then
      log(err)
      error(err)
    end
  end
end
LeanTween.delayedCall(15, guard(function()
  local profile = result.store.load()
  assert(profile.testFixture and profile.testFixture.localSimulation == true, "missing frost fixture marker")
  assert(#result.frost.get_info().openStages == 1, "unearned frost stages must remain closed")
  log("frostInfoReady stage=50190001")
  ld("FrostDungeon", function()
    FrostDungeonService.GetFrostDungeonInfoReq(function()
      OpenWindow(WinResConfig.FrostDungeonWindow.name)
      LeanTween.delayedCall(4, guard(function()
        OpenWindow(WinResConfig.FrostDungeonDetailsWindow.name, nil, 50190001)
        LeanTween.delayedCall(4, guard(function()
          ld("Battle", function()
            ld("Formation", function()
              FormationMgr.TryOpenFormationWindow({
                stageId = 50190001, sceneType = ProtoEnum.SCENE_TYPE.BUFF_STAGE,
                backFunc = function() end,
              })
              LeanTween.delayedCall(8, guard(function()
                local formation = require("FormationWindow")
                formation.TouchCardUp()
                local count = formation.GetEmbattledCardCount()
                assert(count == 8, "original quick formation did not produce eight cards: " .. tostring(count))
                log("originalQuickFormation=8 stage=50190001")
              end))
            end)
          end)
        end))
      end))
    end)
  end)
end))
return result
