local M = { cfg=nil, timelineIndex=1, requests={} }
local installed = false
local originalUpdateProcess

local function to_frame(x)
  if type(x) == 'number' then return math.floor(x * BATTLE_CONFIG_ENUM.FIXED_FPS + 0.5) end
  if type(x) == 'table' then
    if x.frame then return x.frame end
    if x.time or x.sec or x.second then return math.floor((x.time or x.sec or x.second) * BATTLE_CONFIG_ENUM.FIXED_FPS + 0.5) end
  end
  return nil
end

function M.init(cfg)
  M.cfg = cfg or {mode='auto'}
  M.timelineIndex = 1
  M.requests = {}
  local tl = M.cfg.timeline or M.cfg.burst_timeline or {}
  for _,v in ipairs(tl) do
    local f = to_frame(v)
    if f then M.requests[#M.requests+1] = {frame=f, raw=v, fired=false, skipped=false} end
  end
  table.sort(M.requests, function(a,b) return a.frame < b.frame end)
end

local function burst_ready(burst)
  return burst and burst:GetEnergySkillState() == BATTLE_BURST_STATE.TO_BE_ACTIVATED_ENABLE
end

local function request_burst(burst)
  if not burst_ready(burst) then return false end
  BattleOperation.AddBurstOperation(burst.energySkill, BATTLE_CAMP_FLAG.LEFT)
  return true
end

function M.before_frame()
  -- BattleData.Init resets this flag. Keep it enabled so the original burst
  -- implementation automatically chooses cards *inside* an activated burst.
  BattleData.isAuto = true
  local cfg = M.cfg or {}
  local mode = cfg.mode or 'auto'
  if mode == 'hold' or mode == 'none' then return end
  local burst = BattleScene.GetBurst(BATTLE_CAMP_FLAG.LEFT)
  if not burst then return end
  if mode == 'auto' then
    request_burst(burst)
    return
  end
  if mode == 'timeline' or mode == 'script' then
    local r = M.requests[M.timelineIndex]
    if not r then return end
    local cur = BattleControl.curFixedFrame
    if cur < r.frame then return end
    local policy = cfg.timeline_policy or 'at_or_after'
    if request_burst(burst) then
      r.fired = true; r.actual_request_frame = cur
      M.timelineIndex = M.timelineIndex + 1
    elseif policy == 'strict' and cur > r.frame then
      r.skipped = true
      M.timelineIndex = M.timelineIndex + 1
    end
  end
end

function M.install(cfg)
  M.init(cfg)
  -- isAuto only controls automatic card choice *inside* burst. On battle-server path
  -- it does not automatically press the burst button, so trigger timing stays ours.
  BattleData.isAuto = true
  if not installed then
    originalUpdateProcess = BattleControl.UpdateProcess
    BattleControl.UpdateProcess = function(...)
      if BattleScene and not BattleScene.IsBattleOver() then M.before_frame() end
      return originalUpdateProcess(...)
    end
    installed = true
  end
end

function M.report()
  local out = {}
  for i,r in ipairs(M.requests) do
    out[i] = {target_frame=r.frame, actual_request_frame=r.actual_request_frame, fired=r.fired, skipped=r.skipped}
  end
  return out
end
return M
