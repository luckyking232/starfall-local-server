local directory = assert(arg[1])
local fixture = dofile(assert(arg[2]))
package.path = directory .. "/?.lua;" .. package.path

local vectorMeta = {}
local function vec(x, y, z)
  return setmetatable({x = x or 0, y = y or 0, z = z or 0}, vectorMeta)
end
vectorMeta.__add = function(a, b) return vec(a.x + b.x, a.y + b.y, a.z + b.z) end
vectorMeta.__sub = function(a, b) return vec(a.x - b.x, a.y - b.y, a.z - b.z) end
vectorMeta.__mul = function(a, b) return vec(a.x * b, a.y * b, a.z * b) end
Vector2 = setmetatable({right = vec(1, 0), up = vec(0, 1)}, {__call = function(_, ...) return vec(...) end})
Vector3 = setmetatable({negativeInfinity = vec(-math.huge, -math.huge, -math.huge),
  positiveInfinity = vec(math.huge, math.huge, math.huge)}, {__call = function(_, ...) return vec(...) end})
CS = {CollisionUtils = {}, UnityEngine = {Debug = {DrawLine = function() error("unexpected debug draw") end},
  Physics2D = {OverlapCircleAll = function() error("unexpected Unity collision") end}}}
UIContentScaler = {scaleFactor = fixture.geometry.uiContentScale or 1.199400305748}
Stage = {inst = {scaleX = fixture.geometry.stageScaleX or 0.01111111138016}}
Screen = {height = 900}
local cam = {transform = {position = vec(0, 0, -10)}}
function cam:ScreenToWorldPoint(v) return vec(v.x, v.y) end
StageCamera = {main = cam}
UpdateManager = {AddUpdateHandler = function() end, RemoveUpdateHandler = function() end}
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
local function copy(value)
  if type(value) ~= "table" then return value end
  local result = {}
  for k, v in pairs(value) do result[k] = copy(v) end
  return result
end
local controller = require("Activity2_MiniGameController")
local createFruit = assert(up(controller.CreateReadyFruit, "CreateFruit"))
local function transform(x, y)
  return {position = vec(x, y), localEulerAngles = vec()}
end
local function createBody(row)
  local b
  if row.shapeType == ShapeType.Circle then
    b = Circle.New(row.x, row.y, row.radius)
    b:setMass(row.mass)
    b:init()
    if not row.localCenter then
      assert(not row.center or math.abs(row.center[1] - row.x) < 1e-9 or row._updatedCount == 0)
      assert(not row.center or math.abs(row.center[2] - row.y) < 1e-9 or row._updatedCount == 0)
    end
  elseif row.shapeType == ShapeType.Poly then
    b = Rectangle.New()
    b.bodyType, b.mass, b.vertices = row.bodyType, MathConst.Infinity, copy(row.vertices)
    b:init()
  else
    error("unexpected body shape " .. tostring(row.shapeType))
  end
  for key, value in pairs(row) do b[key] = copy(value) end
  return b
end

local function restore(frame)
  local geometry = fixture.geometry
  local min = geometry.clampMin
  local max = geometry.clampMax
  controller.SetMinMax(vec(min.x or min[1], min.y or min[2]), vec(max.x or max[1], max.y or max[2]))
  local root = {LocalToGlobal = function(_, v) return v end}
  controller.Start(root, vec(0, 900), vec(0, 900), function() return {transform = transform(0, 0)} end,
    function() end, function() end, function() end, function() end)
  local world = assert(up(controller.DropReadyFruit, "world"))
  for k, value in pairs(fixture.world) do world[k] = value end
  world.BODY_SN_SEED = frame.before.BODY_SN_SEED
  world.collideManager.penetrated = copy(frame.before.penetrated)
  local bodies, indexed = {}, {}
  for _, row in ipairs(frame.before.bodies) do
    local body = createBody(row)
    indexed[body.id] = body
    bodies[#bodies + 1] = body
  end
  world.bodies = bodies
  local fruits = assert(up(createFruit, "fruits"))
  table.clear(fruits)
  for _, row in ipairs(frame.before.fruits) do
    if row.bodyId then
      local body = assert(indexed[row.bodyId])
      local t = transform(body.x, body.y)
      fruits[#fruits + 1] = {body = body, level = row.level, transform = t, go = {transform = t}}
    end
  end
  return world
end

local function check(frame)
  local world = restore(frame)
  if frame.solverCalls > 0 then world:step(frame.solverDt) end
  assert(#world.bodies == #frame.after.bodies, "body count differs")
  local changes, maxPos, maxVel, maxImpulse = 0, 0, 0, 0
  for i, expected in ipairs(frame.after.bodies) do
    local body = world.bodies[i]
    assert(body.id == expected.id, "body order differs")
    assert(body._to_remove_ == expected._to_remove_, "removal differs")
    if body.sleeping ~= expected.sleeping then changes = changes + 1 end
    maxPos = math.max(maxPos, math.abs(body.x - expected.x), math.abs(body.y - expected.y))
    maxVel = math.max(maxVel, math.abs(body.velX - expected.velX), math.abs(body.velY - expected.velY),
      math.abs(body.velAng - expected.velAng))
  end
  local cm = world.collideManager
  assert(cm.arbiterCount == #frame.after.arbiters, "arbiter count differs")
  for i, expected in ipairs(frame.after.arbiters) do
    local arbiter = cm.arbiters[i]
    assert(arbiter.key == expected.key, "arbiter order differs")
    for j, contact in ipairs(arbiter.contacts) do
      local original = expected.contacts[j]
      maxImpulse = math.max(maxImpulse, math.abs(contact.normalImpulse - original.normalImpulse),
        math.abs(contact.tangentImpulse - original.tangentImpulse))
    end
  end
  assert(changes == 0 and maxPos < 1e-7 and maxVel < 1e-5 and maxImpulse < 1e-5)
  return maxPos, maxVel, maxImpulse
end

local tally = 0
local pos, vel, impulse = 0, 0, 0
for _, frame in ipairs(fixture.frames) do
  local ok, p, v, j = pcall(check, frame)
  if ok then
    tally = tally + 1
    pos, vel, impulse = math.max(pos, p), math.max(vel, v), math.max(impulse, j)
  else
    print(string.format("frame=%d replay divergence %s", frame.frame, p))
  end
end
print(string.format("recorded frames matched=%d/%d positionMaxError=%.8g velocityMaxError=%.8g impulseMaxError=%.8g", tally,
  #fixture.frames, pos, vel, impulse))
assert(tally == #fixture.frames)
