local folder = assert(arg[1])
package.path = folder .. "/?.lua;" .. package.path
local fixture = dofile(folder .. "/failure-fixture.lua")
CS = {UnityEngine = {Debug = {DrawLine = function() error("unexpected DrawLine") end}}}
function table.clear(t) for k in pairs(t) do t[k] = nil end end
require("PhysicsScriptList")

local function copyList(list)
  local copy = {}
  for i, value in ipairs(list) do
    copy[i] = type(value) == "table" and copyList(value) or value
  end
  return copy
end

local function restore(snapshots)
  local world = World.New()
  world.gravityY = -13.72
  for _, record in ipairs(fixture.statics) do
    local polygon = Rectangle.New()
    polygon.bodyType = BodyType.Static
    polygon.mass = MathConst.Infinity
    polygon.vertices = copyList(record.vertices)
    polygon:init()
    polygon.x, polygon.y = record.body.x, record.body.y
    polygon.normals, polygon.aabb = copyList(record.normals), copyList(record.body.aabb)
    polygon.isTrigger = record.body.trigger
    polygon.sleeping = record.body.sleeping
    assert(world:addBody(polygon).id == record.body.id)
  end
  for _, snapshot in ipairs(snapshots) do
    local circle = Circle.New(snapshot.x, snapshot.y, snapshot.radius)
    circle:setMass(1)
    circle:init()
    circle.center, circle.aabb = copyList(snapshot.center), copyList(snapshot.aabb)
    circle.velX, circle.velY, circle.velAng = snapshot.vx, snapshot.vy, snapshot.va
    circle.lastVelX, circle.lastVelY = snapshot.lvx, snapshot.lvy
    circle.sleeping = snapshot.sleeping
    world.BODY_SN_SEED = snapshot.sn
    assert(world:addBody(circle).id == snapshot.id)
  end
  return world
end

local function maximum(world)
  local speed, axis, peak = 0, 0, nil
  for _, body in ipairs(world.bodies) do
    local maxAxis = math.max(math.abs(body.velX), math.abs(body.velY))
    local magnitude = math.sqrt(body.velX ^ 2 + body.velY ^ 2)
    speed = math.max(speed, magnitude)
    if maxAxis > axis then axis, peak = maxAxis, body end
  end
  return speed, axis, peak
end

local function measure(world, expected)
  local rows = {}
  for _, body in ipairs(world.bodies) do rows[body.id] = body end
  local positionError, velocityError = 0, 0
  for _, entry in ipairs(expected.after) do
    local body = assert(rows[entry.id])
    positionError = math.max(positionError, math.abs(body.x - entry.x), math.abs(body.y - entry.y))
    velocityError = math.max(velocityError, math.abs(body.velX - entry.vx), math.abs(body.velY - entry.vy), math.abs(body.velAng - entry.va))
  end
  local cm = world.collideManager
  local impulseError = 0
  assert(#expected.arbiters == cm.arbiterCount, "arbiter count differs")
  for i, expectedArbiter in ipairs(expected.arbiters) do
    local arbiter = cm.arbiters[i]
    assert(arbiter.key == expectedArbiter.key, "arbiter order differs")
    for j, contact in ipairs(arbiter.contacts) do
      impulseError = math.max(impulseError, math.abs(contact.normalImpulse - expectedArbiter.contacts[j].ni),
        math.abs(contact.tangentImpulse - expectedArbiter.contacts[j].ti))
    end
  end
  local speed, axis, b = maximum(world)
  print(string.format("frame=%d dt=%.14g contacts=%d peakSpeed=%.9g maxAxis=%.9g id=%d v=(%.12g,%.12g) posErr=%.4g velErr=%.4g impulseErr=%.4g",
    expected.frame, expected.dt, cm.arbiterCount, speed, axis, b.id, b.velX, b.velY, positionError, velocityError, impulseError))
  assert(positionError < 1e-8 and velocityError < 1e-5 and impulseError < 1e-5)
end

local preceding, failed = table.unpack(fixture.frames)
local world = restore(preceding.before)
world:step(preceding.dt)
measure(world, preceding)
world:step(failed.dt)
measure(world, failed)
local speed, axis, peak = maximum(world)
print(string.format("failure resulting magnitude=%.10f id=%d velocity=(%.10f,%.10f)", speed, peak.id, peak.velX, peak.velY))

for _, dt in ipairs({failed.dt, 0.0001, 0.00025, 0.0005, 0.001, 0.002, 1 / 120, 1 / 60, 1 / 30}) do
  local current = restore(failed.before)
  current:step(dt)
  local _, maxAxis = maximum(current)
  print(string.format("same_snapshot_dt=%.14g peak_component=%.9f", dt, maxAxis))
end

local function nextFrames(mode, nextDt)
  local current = restore(failed.before)
  local consumed = 0
  local worst, outside = 0, 0
  local worldMinX, worldMaxX = 2.7126081726779, 15.079758331991
  local worldMinY, worldMaxY = -12.307441399313, 2.8849617697965
  local function sample()
    for _, b in ipairs(current.bodies) do
      if b.bodyType ~= BodyType.Static and (b.x < worldMinX or b.x > worldMaxX or b.y < worldMinY or b.y > worldMaxY) then
        outside = outside + 1
      end
    end
  end
  local function advance(step)
    current:step(step)
    consumed = consumed + step
    local _, maxAxis = maximum(current)
    worst = math.max(worst, maxAxis)
    sample()
  end
  if mode == "direct" then
    advance(failed.dt)
    advance(nextDt)
  else
    advance(failed.dt + nextDt)
  end
  for i = 1, 120 do advance(nextDt) end
  return consumed, worst, outside
end

for _, nextDt in ipairs({1 / 120, 1 / 60, 1 / 30, preceding.dt}) do
  local tinyDirectTime, directWorst, directOutside = nextFrames("direct", nextDt)
  local batchTime, batchWorst, batchOutside = nextFrames("batch", nextDt)
  assert(tinyDirectTime == batchTime and batchWorst < 100 and batchOutside == 0)
  print(string.format("next=%.14g elapsed=%.14g direct_peak=%.9f batch_peak=%.9f direct_outside_samples=%d batch_outside_samples=%d",
    nextDt, tinyDirectTime, directWorst, batchWorst, directOutside, batchOutside))
end

local function guard(world, minimum)
  local pending = 0
  return function(dt)
    if dt < minimum then
      pending = pending + dt
      return nil
    end
    local forwarded = dt
    if pending > 0 then
      forwarded = dt + pending
      pending = 0
    end
    world:step(forwarded)
    return forwarded
  end
end

local function fingerprint(world)
  local chunks = {}
  local pack = string.pack
  for _, b in ipairs(world.bodies) do
    chunks[#chunks + 1] = pack("<iddddddi", b.id, b.x, b.y, b.velX, b.velY, b.velAng, b.angle, b.sleeping and 1 or 0)
    if b.center then
      chunks[#chunks + 1] = pack("<dd", b.center[1], b.center[2])
    end
    chunks[#chunks + 1] = pack("<dddd", table.unpack(b.aabb))
  end
  local cm = world.collideManager
  chunks[#chunks + 1] = pack("<i", cm.arbiterCount)
  for i = 1, cm.arbiterCount do
    local arbiter = cm.arbiters[i]
    chunks[#chunks + 1] = pack("<iiddd", arbiter.bodyA.id, arbiter.bodyB.id, arbiter.normal[1], arbiter.normal[2], arbiter.overlap)
    for _, contact in ipairs(arbiter.contacts) do
      chunks[#chunks + 1] = pack("<ddd", contact.depth, contact.normalImpulse, contact.tangentImpulse)
    end
  end
  return table.concat(chunks)
end

for _, dt in ipairs({1 / 120, 1 / 60, 1 / 30, preceding.dt}) do
  local ordinary, guarded = restore(failed.before), restore(failed.before)
  local tick = guard(guarded, 0.001)
  for _ = 1, 120 do
    ordinary:step(dt)
    assert(string.pack("<d", tick(dt)) == string.pack("<d", dt))
    assert(fingerprint(ordinary) == fingerprint(guarded))
  end
  print(string.format("normal_dt=%.14g exact_forwarded_bytes_and_state=120/120", dt))
end

do
  local augmented, direct = restore(failed.before), restore(failed.before)
  local tick = guard(augmented, 0.001)
  local dt = 1 / 60
  local initial = fingerprint(augmented)
  local accumulated = 0
  for _, tiny in ipairs({failed.dt, 0.0002, 0, 0.0003}) do
    accumulated = accumulated + tiny
    assert(tick(tiny) == nil and fingerprint(augmented) == initial)
  end
  local forwarded = assert(tick(dt))
  assert(string.pack("<d", forwarded) == string.pack("<d", dt + accumulated))
  direct:step(dt + accumulated)
  assert(fingerprint(augmented) == fingerprint(direct))
  print(string.format("several_tiny_frames=%d effective_dt=%.14g exact_state=true", 4, forwarded))
end
