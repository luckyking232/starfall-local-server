local pack = string.pack

local function restore(world, statics, snapshots)
  world.gravityY = -13.72
  world.BODY_SN_SEED = 1
  table.clear(world.bodies)
  for _, record in ipairs(statics) do
    local saved = record.body
    local body = Rectangle.New()
    body.bodyType = BodyType.Static
    body.mass = MathConst.Infinity
    body.vertices = {}
    for i, vertex in ipairs(record.vertices) do body.vertices[i] = {table.unpack(vertex)} end
    body:init()
    body.x, body.y = saved.x, saved.y
    body.normals = {}
    for i, normal in ipairs(record.normals) do body.normals[i] = {table.unpack(normal)} end
    body.aabb = {table.unpack(saved.aabb)}
    body.isTrigger, body.sleeping = saved.trigger, saved.sleeping
    assert(world:addBody(body).id == saved.id)
  end
  for _, saved in ipairs(snapshots) do
    local body = Circle.New(saved.x, saved.y, saved.radius)
    body:setMass(1)
    body:init()
    body.center, body.aabb = {table.unpack(saved.center)}, {table.unpack(saved.aabb)}
    body.velX, body.velY, body.velAng = saved.vx, saved.vy, saved.va
    body.lastVelX, body.lastVelY = saved.lvx, saved.lvy
    body.sleeping = saved.sleeping
    world.BODY_SN_SEED = saved.sn
    assert(world:addBody(body).id == saved.id)
  end
  return world
end

local function measure(world, expected)
  local rows = {}
  for _, b in ipairs(world.bodies) do rows[b.id] = b end
  local positionError, velocityError, impulseError = 0, 0, 0
  for _, entry in ipairs(expected.after) do
    local b = assert(rows[entry.id])
    positionError = math.max(positionError, math.abs(b.x - entry.x), math.abs(b.y - entry.y))
    velocityError = math.max(velocityError, math.abs(b.velX - entry.vx), math.abs(b.velY - entry.vy),
      math.abs(b.velAng - entry.va))
  end
  local manager = world.collideManager
  assert(#expected.arbiters == manager.arbiterCount, "device arbiter count differs")
  for i, saved in ipairs(expected.arbiters) do
    local arbiter = manager.arbiters[i]
    assert(arbiter.key == saved.key and #arbiter.contacts == #saved.contacts, "device contact order differs")
    for j, contact in ipairs(arbiter.contacts) do
      impulseError = math.max(impulseError, math.abs(contact.normalImpulse - saved.contacts[j].ni),
        math.abs(contact.tangentImpulse - saved.contacts[j].ti))
    end
  end
  print(string.format("DEVICE_FRAME %d contacts=%d position_error=%.3g velocity_error=%.3g impulse_error=%.3g",
    expected.frame, manager.arbiterCount, positionError, velocityError, impulseError))
  assert(positionError < 1e-8 and velocityError < 1e-5 and impulseError < 1e-5)
end

local function fingerprint(world)
  local chunks = {}
  local function add(format, ...) chunks[#chunks + 1] = pack("<" .. format, ...) end
  add("ii", #world.bodies, world.BODY_SN_SEED)
  for _, body in ipairs(world.bodies) do
    add("idddddddi", body.id, body.x, body.y, body.angle, body.velX, body.velY, body.velAng, body.sleepTime,
      body.sleeping and 1 or 0)
    add("dddd", table.unpack(body.aabb))
    if body.center then add("dd", table.unpack(body.center)) end
    if body.last.x then add("dddd", body.last.x, body.last.y, body.last.velX, body.last.velY) end
  end
  local manager = world.collideManager
  add("i", manager.arbiterCount)
  for i = 1, manager.arbiterCount do
    local arbiter = manager.arbiters[i]
    add("iiiddd", arbiter.bodyA.id, arbiter.bodyB.id, arbiter.contactCount, arbiter.normal[1],
      arbiter.normal[2], arbiter.overlap)
    for _, contact in ipairs(arbiter.contacts) do
      add("ddddddddd", contact.depth, contact.normalImpulse, contact.tangentImpulse,
        contact.normalMass, contact.tangentMass, contact.contactOnA[1], contact.contactOnA[2],
        contact.contactOnB[1], contact.contactOnB[2])
      if contact.velocityBias then add("d", contact.velocityBias) end
    end
  end
  return table.concat(chunks)
end

local function observe(world)
  local steps, solve = {}, world.solve
  function world:solve(dt)
    steps[#steps + 1] = dt
    return solve(self, dt)
  end
  return steps
end

local function checkMicrosteps(startHistoricalWorld, reinstall)
  local historical = startHistoricalWorld()
  table.clear(historical.bodies)
  local steps = observe(historical)
  historical:step(0.0002)
  assert(#steps == 0, "an isolated 0.2 ms frame must remain pending")
  local step = historical.step
  reinstall(historical)
  reinstall(historical)
  assert(historical.step == step, "repeated install must preserve the original instance wrapper")
  for _, invalid in ipairs({0, -0.0, -0.001, math.huge, -math.huge, 0 / 0, "0.01", true}) do
    historical:step(invalid)
  end
  historical:step(nil)
  assert(#steps == 0, "zero and invalid inputs must not reach the original solver")
  historical:step(0.0003)
  historical:step(0.0002)
  assert(#steps == 0, "sub-millisecond frames must stay pending")
  historical:step(0.0003)
  assert(#steps == 1 and steps[1] == 0.001, "continuous microsteps must be integrated at the boundary")

  local total, integrated, count = 0.001, steps[1], 1
  local function tick(dt)
    total = total + dt
    historical:step(dt)
    assert(#steps == count or #steps == count + 1, "one input cannot emit multiple solves")
    if #steps > count then
      count = #steps
      local used = steps[count]
      assert(used >= 0.001, "solver must receive at least one millisecond")
      integrated = integrated + used
    end
    local pending = total - integrated
    assert(pending >= -1e-10 and pending < 0.001 + 1e-10,
      string.format("time balance violated: input=%.17g integrated=%.17g", total, integrated))
  end
  for _, dt in ipairs({0.00001, 0.0002, 0.0003}) do
    local before = count
    for _ = 1, 12000 do tick(dt) end
    assert(count > before, "sustained microsteps must advance the solver")
  end
  for _ = 1, 120 do
    tick(0.00001)
    tick(1 / 60)
  end
  assert(math.abs(total - integrated) < 1e-10, "after a normal frame all valid input time is integrated")
  print(string.format("MICROSTEP_BALANCE inputs=36244 solves=%d input=%.12g integrated=%.12g error=%.3g",
    count, total, integrated, total - integrated))

  historical:step(0.0003)
  local nextWorld = startHistoricalWorld()
  assert(nextWorld ~= historical)
  table.clear(nextWorld.bodies)
  local nextSteps = observe(nextWorld)
  nextWorld:step(0.001)
  historical:step(0.001)
  assert(nextSteps[1] == 0.001 and steps[count + 1] == 0.001 + 0.0003,
    "pending time belongs only to the instance that received it")
end

return function(fixture, startHistoricalWorld, case, reinstall)
  if case == "physics-microsteps" then
    return checkMicrosteps(startHistoricalWorld, reinstall)
  end
  local preceding, failed = table.unpack(fixture.frames)
  local tiny = failed.dt
  local stockStep = World.step
  local minX, minY = fixture.statics[1].body.aabb[1], fixture.statics[3].body.aabb[2]
  local maxX, maxY = fixture.statics[2].body.aabb[3], fixture.statics[4].body.aabb[4]

  local function measureBounds(world)
    local peak, outside = 0, 0
    for _, b in ipairs(world.bodies) do
      assert(b.x > -math.huge and b.x < math.huge and b.y > -math.huge and b.y < math.huge,
        "non-finite original position")
      assert(math.abs(b.velX) < math.huge and math.abs(b.velY) < math.huge and math.abs(b.velAng) < math.huge,
        "non-finite original velocity")
      peak = math.max(peak, math.abs(b.velX), math.abs(b.velY))
      if b.x < minX or b.x > maxX or b.y < minY or b.y > maxY then outside = outside + 1 end
    end
    return peak, outside
  end

  local function couple(world, frame)
    return restore(world, fixture.statics, frame.before)
  end

  local original = couple(World.New(), preceding)
  original:step(preceding.dt)
  measure(original, preceding)
  original:step(tiny)
  measure(original, failed)
  local originalPeak = measureBounds(original)
  assert(math.abs(originalPeak - 4157.927646) < 1e-5, "the unmodified solve must reproduce the device impulse")
  original:step(1 / 60)
  local _, outside = measureBounds(original)
  assert(outside > 0, "the unmodified solve must reproduce escaped bodies")
  print(string.format("UNGUARDED_DEVICE_FRAME peak=%.9f outside_next_frame=%d", originalPeak, outside))

  for _, dt in ipairs({1 / 120, 1 / 60, 1 / 30, preceding.dt}) do
    local historical = couple(startHistoricalWorld(), preceding)
    local steps = observe(historical)
    historical:step(preceding.dt)
    measure(historical, preceding)
    local before = fingerprint(historical)
    historical:step(tiny)
    local peak = measureBounds(historical)
    assert(peak < 100, string.format("historical round received the device microstep: peak=%.9f", peak))
    assert(#steps == 1 and fingerprint(historical) == before, "device microstep must remain pending")
    local reference = couple(World.New(), preceding)
    reference:step(preceding.dt)
    reference:step(tiny + dt)
    historical:step(dt)
    assert(pack("<d", steps[2]) == pack("<d", tiny + dt), "one original solve receives all accumulated time")
    local worst, escaped = measureBounds(historical)
    assert(escaped == 0 and fingerprint(reference) == fingerprint(historical))
    for i = 1, 120 do
      reference:step(dt)
      historical:step(dt)
      local axis, samples = measureBounds(historical)
      worst = math.max(worst, axis)
      assert(samples == 0 and fingerprint(reference) == fingerprint(historical))
      assert(pack("<d", steps[i + 2]) == pack("<d", dt), "after the batch normal input must be exact again")
    end
    assert(worst < 100 and #steps == 122)
    print(string.format("BATCHED_DEVICE_FRAME next_dt=%.14g native_peak=%.9f guarded_peak=%.9f outside=0",
      dt, originalPeak, worst))
  end

  for _, dt in ipairs({1 / 120, 1 / 60, 1 / 30, preceding.dt}) do
    local ordinary = couple(World.New(), failed)
    local historical = couple(startHistoricalWorld(), failed)
    local steps = observe(historical)
    assert(ordinary.step == stockStep and World.step == stockStep)
    for i = 1, 120 do
      ordinary:step(dt)
      historical:step(dt)
      assert(#steps == i and pack("<d", steps[i]) == pack("<d", dt), "ordinary input bits changed")
      assert(fingerprint(ordinary) == fingerprint(historical), "ordinary rigid-body/contact trajectory changed")
    end
    print(string.format("NORMAL_TRAJECTORY dt=%.14g exact=120/120", dt))
  end
end
