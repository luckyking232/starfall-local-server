local folder = assert(arg[1])
package.path = folder .. "/?.lua;" .. package.path
local statics = dofile(folder .. "/failure-fixture.lua").statics
CS = {UnityEngine = {Debug = {DrawLine = function() error("unexpected gizmo") end}}}
function table.clear(t) for k in pairs(t) do t[k] = nil end end
require("PhysicsScriptList")

local function copy(t)
  local r = {}
  for i, v in ipairs(t) do r[i] = type(v) == "table" and copy(v) or v end
  return r
end

local function test(direction, horizontalSpeed, verticalSpeed, firstStep)
  local world = World.New()
  world.gravityY = -13.72
  for _, entry in ipairs(statics) do
    local polygon = Rectangle.New()
    polygon.bodyType = BodyType.Static
    polygon.mass = MathConst.Infinity
    polygon.vertices = copy(entry.vertices)
    polygon:init()
    polygon.normals = copy(entry.normals)
    polygon.aabb = copy(entry.body.aabb)
    polygon.isTrigger = entry.body.trigger
    polygon.sleeping = entry.body.sleeping
    polygon.x, polygon.y = entry.body.x, entry.body.y
    world:addBody(polygon)
  end
  local radius = 0.35982010043722
  local leftX, rightX, floorY = statics[1].body.aabb[3], statics[2].body.aabb[1], statics[3].body.aabb[4]
  local baseX = direction == "right" and rightX - radius - 0.01 or (leftX + rightX) / 2
  local circle = Circle.New(baseX, floorY + radius + 0.01, radius)
  circle:setMass(1)
  circle:init()
  circle:updateVertices()
  world:addBody(circle)
  circle.velX, circle.velY = horizontalSpeed, verticalSpeed
  local dt = 0.016666665673256
  local maxAxis, maxWallImpulse = 0, 0
  for frame = 1, 120 do
    world:step(frame == 1 and firstStep or dt)
    maxAxis = math.max(maxAxis, math.abs(circle.velX), math.abs(circle.velY))
    local cm = world.collideManager
    local contacts = {}
    for i = 1, cm.arbiterCount do
      local a = cm.arbiters[i]
      local c = a.contacts[1]
      maxWallImpulse = math.max(maxWallImpulse, math.abs(c.normalImpulse))
      contacts[#contacts+1] = string.format("%s n=(%.3f,%.3f) impulse=%.6f", a.key, a.normal[1], a.normal[2], c.normalImpulse)
    end
    if frame <= 5 then
      print(string.format("%s frame=%d xy=(%.6f,%.6f) v=(%.6f,%.6f) %s", direction, frame, circle.x, circle.y,
        circle.velX, circle.velY, table.concat(contacts, " | ")))
    end
  end
  print(string.format("%s firstDt=%.12f startV=(%.3f,%.3f) finalY=%.6f maxAxis=%.6f maxImpulse=%.6f",
    direction, firstStep or dt, horizontalSpeed, verticalSpeed, circle.y, maxAxis, maxWallImpulse))
  return circle.y
end

assert(test("center", 0, -30) > statics[3].body.aabb[4])
assert(test("right", 30, -30) < statics[3].body.aabb[2])
assert(test("center", 0, -30, 0.13333332538605) < statics[3].body.aabb[2])
