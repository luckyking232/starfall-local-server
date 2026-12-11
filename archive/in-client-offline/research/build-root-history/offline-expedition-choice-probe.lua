local path = CS.UnityEngine.Application.persistentDataPath
local function log(value)
  local file = io.open(path .. "/offline_expedition_choice_probe.txt", "a")
  if file then
    file:write(tostring(value) .. "\n")
    file:close()
  end
end
local originalEnterHome = ActorMgr.EnterHome
ActorMgr.EnterHome = function(...)
  originalEnterHome(...)
  LeanTween.delayedCall(8, function()
    if WinResConfig.NoticeWindow and UIMgr:IsWindowOpen(WinResConfig.NoticeWindow.name) then
      UIMgr:CloseWindow(WinResConfig.NoticeWindow.name)
    end
    ld("Expedition", function()
      OpenWindow(WinResConfig.ExpeditionWindow.name)
      LeanTween.delayedCall(2, function()
        OpenWindow(WinResConfig.ExpeditionBattleChoiceWindow.name)
        LeanTween.delayedCall(12, function()
          local ok, err = xpcall(function()
            local window = require("ExpeditionBattleChoiceWindow")
            local uis, playing
            for index = 1, 30 do
              local name, value = debug.getupvalue(window.InitBtn, index)
              if not name then break end
              if name == "uis" then uis = value end
              if name == "playing" then playing = index end
            end
            log("playing=" .. tostring(playing and select(2, debug.getupvalue(window.InitBtn, playing))))
            local map = uis.Main.MapList:GetChildAt(0)
            local chapter = ExpeditionData.GetData().chapters[1]
            local config = TableData.GetConfig(chapter.chapterId, "BaseChapter")
            log("stages=" .. tostring(#config.stages))
            for index = 1, #config.stages do
              local tips = map:GetChild("Tips" .. tostring(index))
              if not tips then log("missing-tips=" .. tostring(index)) end
            end
            local node = map:GetChild("Tips1"):GetChild("MapTipsBtn")
            node.onClick:Call()
            log("node1-called")
            LeanTween.delayedCall(6, function()
              local stage = require("ExpeditionStageWindow")
              local stageUis
              for index = 1, 20 do
                local name, value = debug.getupvalue(stage.InitBtn, index)
                if not name then break end
                if name == "uis" then stageUis = value break end
              end
              local opened, openError = xpcall(function()
                stageUis.Main.ArrangeStartBtn.onClick:Call()
              end, debug.traceback)
              log("open-formation=" .. tostring(opened) .. " error=" .. tostring(openError))
            end)
          end, debug.traceback)
          log("choice-result=" .. tostring(ok) .. " error=" .. tostring(err))
        end)
      end)
    end)
  end)
end
