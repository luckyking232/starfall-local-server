local historical = require("OfflineHistoricalMiniGame")
local M = {activityId = 70060501, stageId = 70440001, gameId = 70441001}
local ACTIVITY, STAGE, GAME = M.activityId, M.stageId, M.gameId
local config, listsMatch = historical.config, historical.lists_match
local flowerLimits = {40, 20, 8}

function M.config()
  local activity, stage, game = config(ACTIVITY, "BaseActivity"),
    config(STAGE, "BaseActivityStageConfig"), config(GAME, "BaseActivityStageGame")
  assert(activity and tonumber(activity.parameter) == STAGE and stage and stage.show_id == 1
    and listsMatch(stage.game_id, {GAME}) and game and stage.game_type == 1 and game.game_type == 1
    and stage.game_score == 1020 and stage.game_score == game.game_score
    and stage.game_day_score == 2000 and stage.game_day_score == game.game_day_score
    and listsMatch(stage.game_config, {10, 15, 40}) and listsMatch(stage.game_config, game.game_config)
    and listsMatch(stage.game_day_reward, {"1:21001001:100"})
    and listsMatch(stage.game_day_reward, game.game_day_reward)
    and listsMatch(stage.game_task_id, game.game_task_id), "花田采撷配置待核对")
  return stage
end

function M.round_counts(counts, round, stage)
  if round.seconds ~= 180 or type(counts) ~= "table" or type(round.counts) ~= "table" then return end
  local point, collected = 0, {}
  for kind, rawCount in pairs(counts) do
    local limit = flowerLimits[kind]
    local count = type(rawCount) == "number" and math.tointeger(rawCount)
    if not limit or not count or count < 0 or count > limit or count ~= (round.counts[kind] or 0) then return end
    if count > 0 then collected[kind] = count end
    point = point + count * stage.game_config[kind]
  end
  for kind, count in pairs(round.counts) do
    if collected[kind] ~= count then return end
  end
  if point == round.point and point > 0 and point <= stage.game_score then return collected end
end

function M.new(store, session, slot, now)
  return historical.new({
    activityId = ACTIVITY, gameId = GAME, firstTask = 70460101, title = "花田采撷",
    begin_block = function(state)
      if state and (state.miniDailyNum ~= 0 or state.completedHarvests ~= 0 or state.miniScore ~= 0
          or state.miniDailyScore ~= 0 or state.miniHighScore ~= 0 or next(state.records)
          or next(state.rounds) or next(state.claimedTasks) or state.miniDailyStat ~= ProtoEnum.TASK_STATE.NORMAL) then
        return "已完成首局，后续规则待核对"
      end
    end,
    round_counts = M.round_counts,
    score_block = function(state, point, stage)
      if (state and state.miniDailyScore or 0) + point >= stage.game_day_score then
        return "今日积分上限规则待核对"
      end
    end,
  }, store, session, slot, now)
end

return M
