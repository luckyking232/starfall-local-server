local historical = require("OfflineHistoricalMiniGame")
local M = {activityId = 70060502, stageId = 70440002, gameId = 70441002}
local ACTIVITY, STAGE, GAME = M.activityId, M.stageId, M.gameId
local config, listsMatch = historical.config, historical.lists_match

function M.config()
  local activity, stage, game = config(ACTIVITY, "BaseActivity"),
    config(STAGE, "BaseActivityStageConfig"), config(GAME, "BaseActivityStageGame")
  assert(activity and tonumber(activity.parameter) == STAGE and stage and stage.show_id == 2
    and stage.game_id[1] == GAME and game and stage.game_type == 2 and game.game_type == 2
    and stage.game_day_num == 2 and stage.game_day_num == game.game_day_num
    and #stage.game_config == 11 and listsMatch(stage.game_config, game.game_config)
    and listsMatch(stage.game_day_reward, game.game_day_reward)
    and listsMatch(stage.game_task_id, game.game_task_id), "丰盈仓廪配置待核对")
  return stage
end

function M.new(store, session, slot, now)
  return historical.new({
    activityId = ACTIVITY, gameId = GAME, firstTask = 70460201, title = "丰盈仓廪",
    begin_block = function(state, stage)
      if state and state.miniDailyNum >= stage.game_day_num then
        return "已完成两次，后续规则待核对"
      end
    end,
    round_counts = function(counts) if next(counts) == nil then return {} end end,
  }, store, session, slot, now)
end

return M
