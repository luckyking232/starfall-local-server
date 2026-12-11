local M = {}

local DAY_SECONDS = 86400
-- UTC+8 05:00 日界等价于 UTC 21:00；时间戳加 10800 后日界对齐 86400 整数倍
local RESET_SHIFT = 8 * 3600 - 5 * 3600

local function requireTimestamp(value)
  if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
    error("时间戳必须是有限数值：" .. tostring(value))
  end
  return value
end

function M.next_daily_reset(timestamp)
  requireTimestamp(timestamp)
  return (math.floor((timestamp + RESET_SHIFT) / DAY_SECONDS) + 1) * DAY_SECONDS - RESET_SHIFT
end

function M.day_key(timestamp)
  requireTimestamp(timestamp)
  local boundary = math.floor((timestamp + RESET_SHIFT) / DAY_SECONDS) * DAY_SECONDS - RESET_SHIFT
  return os.date("!%Y-%m-%d", boundary + 8 * 3600)
end

return M
