local root = assert(arg[1])
package.path = root .. "/?.lua;" .. package.path

local vectorMeta = {}
local function vector(x, y, z)
  return setmetatable({x = x or 0, y = y or 0, z = z or 0}, vectorMeta)
end
vectorMeta.__add = function(a, b) return vector(a.x + b.x, a.y + b.y, a.z + b.z) end
vectorMeta.__sub = function(a, b) return vector(a.x - b.x, a.y - b.y, a.z - b.z) end
vectorMeta.__mul = function(a, b) return vector(a.x * b, a.y * b, a.z * b) end
Vector2 = setmetatable({right = vector(1, 0), up = vector(0, 1)}, {__call = function(_, ...) return vector(...) end})
Vector3 = setmetatable({negativeInfinity = vector(-math.huge, -math.huge, -math.huge),
  positiveInfinity = vector(math.huge, math.huge, math.huge)}, {__call = function(_, ...) return vector(...) end})

local function unused() error("unused Unity API") end
CS = {CollisionUtils = {}, UnityEngine = {Debug = {DrawLine = unused}, Physics2D = {OverlapCircleAll = unused}}}
local scale = 1.199400305748 * 0.01111111138016
UIContentScaler = {scaleFactor = 1.199400305748}
Stage = {inst = {scaleX = 0.01111111138016}}
Screen = {height = 900}
Time = {deltaTime = 0.016666665673256}
local cam = {transform = {position = vector(0, 0, -10)}}
function cam:ScreenToWorldPoint(v) return vector(v.x * scale, v.y * scale - 900 * scale) end
function cam:WorldToScreenPoint(v) return vector(v.x / scale, v.y / scale + 900) end
StageCamera = {main = cam}
local view = {LocalToGlobal = function(_, v) return v end, GlobalToLocal = function(_, v) return v end}

local update
UpdateManager = {AddUpdateHandler = function(fn) update = fn end, RemoveUpdateHandler = function() end}
function table.clear(t) for k in pairs(t) do t[k] = nil end end
function table.keyof(t, value, field)
  for k, item in ipairs(t) do
    if (field and item[field] or item) == value then return k end
  end
end
local function up(fn, key)
  for i = 1, debug.getinfo(fn, "u").nups do
    local name, value = debug.getupvalue(fn, i)
    if name == key then return value end
  end
end

local controller = require("Activity2_MiniGameController")
local create = up(controller.CreateReadyFruit, "CreateFruit")
local dt = Time.deltaTime

local function circle(x, y, radius)
  local body = Circle.New(x, y, radius)
  body:setMass(1)
  body:init()
  return body
end

local function directContact(contactStep)
  local world = World.New()
  world.gravityY = -13.72
  local wall = Rectangle.New()
  wall.bodyType = BodyType.Static
  wall.mass = MathConst.Infinity
  wall.vertices = {{-3,-2},{3,-2},{3,0},{-3,0}}
  wall:init()
  world:addBody(wall)
  local body = circle(0, 0.49, 0.5)
  world:addBody(body)
  world:step(dt)
  local preY = body.y
  world:step(contactStep)
  local contactSpeed = body.velY
  local arbiter = world.collideManager.arbiters[1]
  world:step(dt)
  local normalStepY = body.y
  for _ = 1, 60 do world:step(dt) end
  print(string.format("dt=%.9g preY=%.6f contactVY=%.6f overlap=%.6f nextY=%.6f yAfter1s=%.6f", contactStep, preY,
    contactSpeed, arbiter.overlap, normalStepY, body.y))
end

local function round(seed, firstStep, replayLevels, hold)
  local interval = firstStep or dt
  Time.deltaTime = interval
  math.randomseed(seed)
  local originalRandom = math.random
  if replayLevels then
    local index = 0
    math.random = function(...)
      index = index + 1
      return replayLevels[index] or originalRandom(...)
    end
  end
  local maxX, maxY, maxSpeed, maxImpulse, maxDepth = 0, 0, 0, 0, 0
  local ended, combined, escaped, first = false, 0, 0, "-"
  local nDrop = 0
  local originalNextX = 8.89555
  controller.SetMinMax(vector(5.39, -9.66), vector(12.41, -1.25))
  controller.Start(view, vector(8.8995 / scale, 4.716 / scale), vector(8.8995 / scale, 1.25 / scale), function(_, ready)
    return {transform = {position = vector(ready and originalNextX or 0, -0.51355), localEulerAngles = vector(0, 0)}}
  end, function() end, function() ended = true end, function() end, function() combined = combined + 1 end)
  local world = up(update, "world")
  local marked = {}
  for frame = 1, math.ceil((hold and hold + 3 or 12) / interval) do
    local t = frame * interval
    if t <= 0.6 then
      local pos = controller.MoveReadyFruit(-1)
      if pos then originalNextX = pos.x end
    elseif t > 0.85 and t <= 1.45 then
      local pos = controller.MoveReadyFruit(1)
      if pos then originalNextX = pos.x end
    end
    if (t > 0.6 and t <= 0.85) or (t > 1.45 and t <= (hold and hold + 1.45 or 9.45)) then
      local ready = up(controller.MoveReadyFruit, "readyFruit")
      if ready then nDrop = nDrop + 1 end
      controller.DropReadyFruit()
    end
    update()
    for _, fruit in ipairs(up(create, "fruits")) do
      local b = fruit.body
      if b.id then
        maxX = math.max(maxX, math.abs(b.x - 8.9))
        maxY = math.max(maxY, math.abs(b.y + 4.716))
        maxSpeed = math.max(maxSpeed, math.sqrt(b.velX * b.velX + b.velY * b.velY))
        if not marked[b.id] and (math.abs(b.x - 8.9) > 7 or math.abs(b.y + 4.716) > 8) then
          if escaped == 0 then first = string.format("t=%.4f,id=%d,xy=(%.4f,%.4f),v=(%.4f,%.4f)", t, b.id, b.x, b.y, b.velX, b.velY) end
          escaped = escaped + 1
          marked[b.id] = true
        end
      end
    end
    for i = 1, world.collideManager.arbiterCount do
      local arb = world.collideManager.arbiters[i]
      for _, c in ipairs(arb.contacts) do
        maxImpulse = math.max(maxImpulse, math.abs(c.normalImpulse))
        maxDepth = math.max(maxDepth, math.abs(c.depth))
      end
    end
    if ended then break end
  end
  controller.Release()
  math.random = originalRandom
  return {seed = seed, dt = interval, dropped = nDrop, combined = combined, escaped = escaped, ended = ended,
    maxX = maxX, maxY = maxY, maxSpeed = maxSpeed, maxImpulse = maxImpulse, maxDepth = maxDepth, first = first}
end

local function printRound(r)
  print(string.format("seed=%d dt=%.9g dropped=%d combined=%d far=%d ended=%s maxX=%.4f maxY=%.4f maxSpeed=%.4f maxImpulse=%.4f maxDepth=%.4f %s",
    r.seed, r.dt, r.dropped, r.combined, r.escaped, tostring(r.ended), r.maxX, r.maxY, r.maxSpeed, r.maxImpulse, r.maxDepth, r.first))
end

print("controller=" .. debug.getinfo(update or controller.Start, "S").source .. " world=" .. debug.getinfo(World.step, "S").source)
if arg[2] == "long" then
  local count = tonumber(arg[3]) or 12
  for seed = 1, count do printRound(round(seed, dt, nil, 50)) end
  return
end
directContact(dt)
directContact(1e-6)
directContact(1e-7)
for _, step in ipairs({dt, dt / 2}) do
  local worst, maxEscaped, totalFar, roundsEnded = nil, 0, 0, 0
  for seed = 1, 120 do
    local r = round(seed, step)
    if not worst or r.maxSpeed > worst.maxSpeed then worst = r end
    maxEscaped = math.max(maxEscaped, r.escaped)
    totalFar = totalFar + (r.escaped > 0 and 1 or 0)
    roundsEnded = roundsEnded + (r.ended and 1 or 0)
  end
  print(string.format("rounds=120 dt=%.9g roundsFar=%d maxEscaped=%d naturalEnd=%d", step, totalFar, maxEscaped, roundsEnded))
  printRound(worst)
end
