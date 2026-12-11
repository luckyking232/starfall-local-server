local bag = require("OfflineBag")
local time = require("OfflineTime")
local M = {}
local INT32_MAX, UINT32_MAX = 0x7fffffff, 0xffffffff
local CROSS_DAY = "跨日规则待核对，已保留成绩"

local function integer(value)
  if type(value) == "number" or type(value) == "string" and value:match("^%d+$") then
    return math.tointeger(value)
  end
end

local function config(id, name)
  return TableData.GetConfig(id, name, true)
end

local function listsMatch(a, b)
  if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then return false end
  for i, value in ipairs(a) do
    if value ~= b[i] then return false end
  end
  return true
end

M.config = config
M.lists_match = listsMatch

function M.new(settings, store, session, slot, now)
  local ACTIVITY, GAME = settings.activityId, settings.gameId
  local FIRST_TASK, LAST_TASK = settings.firstTask, settings.firstTask + 11
  local ACTIVITY_KEY, GAME_KEY = tostring(ACTIVITY), tostring(GAME)

  local function ledger(profile, create)
    local activities = profile.historicalMiniGames
    local games = activities and activities[ACTIVITY_KEY]
    local state = games and games[GAME_KEY]
    if state or not create then return state end
    state = {records = {}, rounds = {}, claimedTasks = {}, completedHarvests = 0, miniScore = 0, miniHighScore = 0,
      miniDailyScore = 0, miniDailyNum = 0, miniDailyStat = ProtoEnum.TASK_STATE.NORMAL}
    profile.historicalMiniGames = activities or {}
    profile.historicalMiniGames[ACTIVITY_KEY] = games or {}
    profile.historicalMiniGames[ACTIVITY_KEY][GAME_KEY] = state
    return state
  end

  local function closedDay(state, stamp)
    -- This existing offline marker can stop an unverified transition. It never resets this game.
    return state and state.dayMarker ~= time.day_key(stamp)
  end

  local function refuse(reason)
    error({_offlineDisabledReason = reason}, 0)
  end

  local function receipt(profile, key)
    local receiptRow = profile.processed_transactions and profile.processed_transactions[key]
    return receiptRow and receiptRow.result
  end

  local function gameRequest(msg)
    return type(msg) == "table" and msg.activityId == ACTIVITY and msg.gameId == GAME
  end

  local function emptyDefault(value)
    return value == nil or value == 0
  end

  local mini = {handlers = {}}
  local prefix = "historicalMiniGame:" .. ACTIVITY_KEY .. ":" .. GAME_KEY .. ":"
  -- Local task identities reserve the high positive int64 range. The same slot and
  -- frozen activity/game produce stable IDs, independently of a Lua number's float range.
  local slotHash = 0xcbf29ce484222325
  local namespace = slot .. ":" .. ACTIVITY_KEY .. ":" .. GAME_KEY
  for i = 1, #namespace do slotHash = (slotHash ~ namespace:byte(i)) * 0x100000001b3 end
  local uidBase = 0x6000000000000000 | (slotHash & 0x1fffffffffffff) << 8

  local function taskUid(id)
    return uidBase + id - FIRST_TASK + 1
  end

  function mini.owns_task(msg)
    if type(msg) ~= "table" or msg.activityId ~= ACTIVITY then return false end
    local uid = integer(msg.taskUid)
    return uid and uid >= taskUid(FIRST_TASK) and uid <= taskUid(LAST_TASK)
  end

  local function taskDefinition(id)
    local task = config(id, "BaseTask")
    local threshold = id - FIRST_TASK + 1
    local parameter = task and task.task_parameter
    if not (task and task.task_condition == 267 and task.task_max == 1
        and type(parameter) == "table" and #parameter == 3 and parameter[1] == threshold
        and parameter[2] == ACTIVITY and parameter[3] == GAME
        and listsMatch(task.open_condition, {"70020100:1"})) then
      return nil
    end
    return task, threshold
  end

  local function taskInfo(profile, state, id, threshold)
    local value = math.min(state and state.completedHarvests or 0, threshold)
    local status = ProtoEnum.TASK_STATE
    local claimed = state and state.claimedTasks[tostring(id)]
    return {uin = integer(profile.actor.uin), uid = taskUid(id), taskId = id, value = value,
      startStamp = state and state.firstStamp or 0,
      state = claimed and status.REWARD or value >= threshold and status.FINISHED or status.NORMAL}
  end

  local function info(profile, stage)
    local state = ledger(profile, false)
    local tasks = {}
    if (integer(profile.actor.level) or 0) >= 1 then
      for _, id in ipairs(stage.game_task_id) do
        local task, threshold = taskDefinition(id)
        if task and id >= FIRST_TASK and id <= LAST_TASK then
          tasks[#tasks + 1] = taskInfo(profile, state, id, threshold)
        end
      end
    end
    return {gameId = GAME, taskList = tasks, records = state and state.records or {},
      miniScore = state and state.miniScore or 0, miniHighScore = state and state.miniHighScore or 0,
      miniDailyScore = state and state.miniDailyScore or 0, miniDailyNum = state and state.miniDailyNum or 0,
      miniDailyStat = state and state.miniDailyStat or ProtoEnum.TASK_STATE.NORMAL, extraCount = {}}
  end

  local function operate(action)
    local ok, response, changed = pcall(action)
    if ok then return response, changed end
    if type(response) == "table" and response._offlineDisabledReason then return response end
    if type(response) == "table" and response.replay then return response.replay, false end
    error(response, 0)
  end

  local function settle(name, head, identity, change)
    local raw = head and head.sequence
    local sequence = type(raw) == "number" and integer(raw)
    if not sequence or sequence < 0 or sequence > UINT32_MAX then refuse("小游戏请求序号无效") end
    local key = prefix .. name .. ":" .. session .. ":" .. sequence
    local applied, oldOrNew = store.settle_once(key, function(profile)
      return {identity = identity, response = change(profile, key)}
    end)
    if type(oldOrNew) ~= "table" or oldOrNew.identity ~= identity or type(oldOrNew.response) ~= "table" then
      refuse("小游戏回执归属无效")
    end
    return oldOrNew.response, applied
  end

  local function grant(profile, encoded, stamp)
    local rewards = {}
    for _, entry in ipairs(encoded) do
      local reward, reason = bag.parse_permanent_item_reward(entry, 1, settings.title)
      if not reward then refuse(reason) end
      local row = bag.grant_permanent_item(profile, reward, stamp)
      rewards[#rewards + 1] = {item = {tupleType = ProtoEnum.TUPLE_TYPE.ITEM, itemId = reward.itemId,
        count = reward.count, uid = integer(row.itemUid)}, changeItem = {}, isNew = false}
    end
    assert(#rewards > 0, settings.title .. "奖项缺失")
    profile.itemsDirty = true
    return rewards
  end

  function mini.begin_block(stage)
    local state = ledger(store.load(), false)
    if closedDay(state, now()) then return CROSS_DAY end
    return settings.begin_block(state, stage)
  end

  function mini.start_marker()
    return time.day_key(now())
  end

  mini.handlers.ActivityGetMiniGameReq = function(msg, _head, context)
    if not context or not gameRequest(msg) then return {_offlineDisabledReason = "请从本地历史模式进入" .. settings.title} end
    return info(store.load(), context.scope.stage)
  end

  mini.handlers.ActivityPlayMiniGameReq = function(msg, head, context)
    return operate(function()
      local round = context and context.round
      local record = type(msg) == "table" and msg.records
      if not (round and round.finished and not round.invalid and gameRequest(msg)
          and type(record) == "table" and type(record.counts) == "table"
          and record.stamp == 0 and record.point == round.point and msg.playSec == round.seconds
          and emptyDefault(msg.extStat) and round.point > 0 and round.point <= INT32_MAX) then
        refuse("缺少有效的原局结算")
      end
      local stage = context.scope.stage
      local counts = settings.round_counts(record.counts, round, stage)
      if not counts then refuse("缺少有效的原局结算") end
      return settle("play", head, round.id, function(profile, key)
        local state = ledger(profile, false)
        local prior = state and state.rounds[round.id]
        if prior then
          local saved = receipt(profile, prior)
          assert(saved and saved.identity == round.id and type(saved.response) == "table", "小游戏局回执缺失")
          error({replay = saved.response}, 0)
        end
        local stamp = now()
        if round.dayMarker ~= time.day_key(stamp) or closedDay(state, stamp) then refuse(CROSS_DAY) end
        local reason = settings.begin_block(state, stage)
        if reason then refuse(reason) end
        if settings.score_block then
          reason = settings.score_block(state, round.point, stage)
          if reason then refuse(reason) end
        end
        state = state or ledger(profile, true)
        if state.miniScore > INT32_MAX - round.point or state.miniDailyScore > INT32_MAX - round.point then
          refuse("小游戏积分超出协议范围")
        end
        state.dayMarker, state.firstStamp = round.dayMarker, state.firstStamp or stamp
        state.records[#state.records + 1] = {counts = counts, point = round.point, stamp = stamp}
        state.rounds[round.id] = key
        state.miniScore = state.miniScore + round.point
        state.miniDailyScore = state.miniDailyScore + round.point
        state.miniDailyNum = state.miniDailyNum + 1
        state.completedHarvests = state.completedHarvests + 1
        state.miniHighScore = math.max(state.miniHighScore, round.point)
        if state.miniDailyStat == ProtoEnum.TASK_STATE.NORMAL then state.miniDailyStat = ProtoEnum.TASK_STATE.FINISHED end
        return {}
      end)
    end)
  end

  mini.handlers.ActivityRewardMiniGameReq = function(msg, head, context)
    return operate(function()
      if not (context and gameRequest(msg) and emptyDefault(msg.subId)) then refuse("日奖请求不属于" .. settings.title) end
      return settle("daily", head, "daily", function(profile)
        local state, stamp = ledger(profile, false), now()
        if closedDay(state, stamp) then refuse(CROSS_DAY) end
        if not state or state.miniDailyStat ~= ProtoEnum.TASK_STATE.FINISHED then refuse("日奖当前不可领取") end
        local drops = grant(profile, context.scope.stage.game_day_reward, stamp)
        state.miniDailyStat = ProtoEnum.TASK_STATE.REWARD
        return {gameId = GAME, rewards = drops, miniDailyStat = state.miniDailyStat, extraCount = {}}
      end)
    end)
  end

  mini.handlers.ActivityStageTaskRewardReq = function(msg, head, context)
    return operate(function()
      if not (context and mini.owns_task(msg)) then refuse("任务不属于本地历史模式") end
      local uid = integer(msg.taskUid)
      local id = FIRST_TASK + uid - uidBase - 1
      return settle("task", head, uid, function(profile)
        local state, stamp = ledger(profile, false), now()
        if closedDay(state, stamp) then refuse(CROSS_DAY) end
        local task, threshold = taskDefinition(id)
        if not task or (integer(profile.actor.level) or 0) < 1 then refuse("小游戏任务开放条件待核对") end
        local current = taskInfo(profile, state, id, threshold)
        if current.state ~= ProtoEnum.TASK_STATE.FINISHED then refuse("小游戏任务当前不可领取") end
        local drops = grant(profile, task.reward, stamp)
        state.claimedTasks[tostring(id)] = true
        current.state = ProtoEnum.TASK_STATE.REWARD
        return {rewards = drops, changeTask = {current}}
      end)
    end)
  end

  return mini
end

return M
