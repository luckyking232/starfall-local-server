local M = {}
local MINIMUM_STEP = 0.001
local INSTALLED = "_offlineHistoricalMini2Physics"

function M.install(world)
  assert(type(world) == "table", "丰盈仓廪缺少原客户端物理世界")
  if rawget(world, INSTALLED) then return end
  local step = world.step
  assert(type(step) == "function", "丰盈仓廪缺少原客户端物理步进")

  -- The original contact correction divides penetration depth by dt.
  local pending = 0
  rawset(world, "step", function(self, dt, ...)
    if type(dt) ~= "number" or not (dt > 0 and dt < math.huge) then return end

    if pending ~= 0 or dt < MINIMUM_STEP then
      dt = pending + dt
      if dt < MINIMUM_STEP then
        pending = dt
        return
      end
      pending = 0
    end
    return step(self, dt, ...)
  end)
  rawset(world, INSTALLED, true)
end

return M
