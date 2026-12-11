local root, case = arg[1], arg[2]
local directory = root .. "/StarfallStandalone"
local main, backup = directory .. "/profile.json", directory .. "/profile.backup.json"

if package.config:sub(1, 1) == "\\" then
  -- Model Android's atomic rename replacement using the real host filesystem.
  local python = assert(os.getenv("PACKED_STORE_TEST_PYTHON"))
  os.rename = function(source, destination)
    return os.execute(('""%s" "tests/test_packed_store.py" --replace "%s" "%s""'):format(
      python, source, destination))
  end
end

package.path = "runtime/?.lua;" .. package.path
local json = require("StandaloneJson")
local PackedStore = require("PackedStore")
local seed = {actor = {createStamp = 0}, large = math.maxinteger, small = math.mininteger}

local function read(path)
  local file = assert(io.open(path, "rb"))
  local content = assert(file:read("a"))
  assert(file:close())
  return content
end

local function write(path, content)
  local file = assert(io.open(path, "wb"))
  assert(file:write(content))
  assert(file:close())
end

local function expectError(expected, result, reason)
  assert(result == nil and reason == expected, tostring(reason) .. " (expected " .. expected .. ")")
end

local function validateActor(profile)
  return type(profile.actor) == "table" and math.type(profile.actor.createStamp) == "integer"
end

local function store()
  return PackedStore.new(root, json, seed, nil, validateActor)
end

local function saved()
  local current = store()
  local initialized = assert(current:load())
  initialized.profile.actor.createStamp = 111
  assert(current:save(initialized.profile, initialized.revision))
  assert(current:beginSession())
  return current
end

local tests = {}

tests["first-login"] = function()
  local current = store()
  expectError("PROFILE_UNINITIALIZED", current:save(seed, 1))
  expectError("PROFILE_UNINITIALIZED", current:beginSession())
  expectError("BRIDGE_READY_CANCELLED", current:load(function() return false end))
  assert(not io.open(main, "rb") and not io.open(backup, "rb"))
  local initial = assert(current:load(function() return true end))
  assert(initial.revision == 1 and initial.session == 0 and initial.profile.actor.createStamp == 0)
  assert(initial.profile ~= seed and initial.profile.actor ~= seed.actor)
  initial.profile.actor.createStamp = 12345
  assert(seed.actor.createStamp == 0 and assert(current:load()).profile.actor.createStamp == 0)
  local stored = assert(current:save(initial.profile, initial.revision))
  assert(stored.revision == 2 and stored.session == 0 and stored.profile.actor.createStamp == 12345)
  local loggedIn = assert(current:beginSession())
  assert(loggedIn.revision == 3 and loggedIn.session == 1 and loggedIn.profile.actor.createStamp == 12345)
end

tests.restart = function()
  local current = PackedStore.new(root, json, {actor = {createStamp = 1}})
  local state = assert(current:load())
  assert(state.revision == 3 and state.session == 1 and state.profile.actor.createStamp == 12345)
  assert(math.type(state.profile.small) == "integer" and state.profile.small == math.mininteger)
  assert(math.type(state.profile.large) == "integer" and state.profile.large == math.maxinteger)
  assert(read(main):find('"large":9223372036854775807', 1, true))
  assert(read(main):find('"small":-9223372036854775808', 1, true))
  local session = assert(current:beginSession())
  assert(session.revision == 4 and session.session == 2)
end

tests["compare-and-swap"] = function()
  local current, rival = saved(), store()
  local initial = assert(current:load())
  assert(rival:beginSession())
  local mainBefore, backupBefore = read(main), read(backup)
  initial.profile.actor.createStamp = 42
  expectError("REVISION_CONFLICT", current:save(initial.profile, initial.revision))
  assert(read(main) == mainBefore and read(backup) == backupBefore)
  local state = assert(current:load())
  assert(state.revision == 4 and state.session == 2 and state.profile.actor.createStamp == 111)
end

tests["invalid-profile"] = function()
  local current = saved()
  local mainBefore, backupBefore = read(main), read(backup)
  local cycle = {}
  cycle.self = cycle
  for _, invalid in ipairs({json.decode("[]"), json.null, cycle, {math.huge}}) do
    expectError("INVALID_PROFILE", current:save(invalid, 3))
  end
  expectError("INVALID_PROFILE", current:save(seed, 3.0))
  assert(read(main) == mainBefore and read(backup) == backupBefore)
end

tests["invalid-storage"] = function()
  local current = store()
  for _, invalid in ipairs({"partial", '{"schema":2,"revision":1,"session":0,"profile":{}}',
    '{"schema":1,"revision":1.0,"session":0,"profile":{}}',
    '{"schema":1,"revision":1,"session":-1,"profile":{}}',
    '{"schema":1,"revision":9223372036854775808,"session":0,"profile":{}}',
    '{"schema":1,"revision":1,"session":0,"profile":[]}'}) do
    write(main, invalid)
    write(backup, invalid)
    expectError("STORAGE_INVALID_PROFILE", current:load())
    expectError("STORAGE_INVALID_PROFILE", current:beginSession())
    assert(read(main) == invalid and read(backup) == invalid)
  end
  assert(os.remove(backup))
  expectError("STORAGE_INVALID_PROFILE", current:load())
end

tests["business-invalid-storage"] = function()
  local current = saved()
  local unusable = '{"schema":1,"revision":3,"session":1,"profile":{"actor":{"createStamp":"wrong"}}}'
  write(main, unusable)
  local recovered = assert(current:load())
  assert(recovered.revision == 2 and recovered.session == 0 and recovered.profile.actor.createStamp == 111)
  write(backup, unusable)
  expectError("STORAGE_INVALID_PROFILE", current:load())
  assert(read(main) == unusable and read(backup) == unusable)
end

tests["business-invalid-save"] = function()
  saved()
  local mainBefore, backupBefore = read(main), read(backup)
  local current = PackedStore.new(root, json, seed, nil, function(profile)
    if profile.actor == "raise" then error("validator failure") end
    if profile.actor == "truthy" then return "true" end
    return validateActor(profile)
  end)
  for _, invalid in ipairs({{}, {actor = "raise"}, {actor = "truthy"}}) do
    expectError("INVALID_PROFILE", current:save(invalid, 3))
    assert(read(main) == mainBefore and read(backup) == backupBefore)
  end
end

tests["business-invalid-seed"] = function()
  local current = PackedStore.new(root, json, {}, nil, validateActor)
  expectError("SEED_INVALID", current:load())
  assert(not io.open(main, "rb") and not io.open(backup, "rb"))
end

tests["counter-exhausted"] = function()
  local current = store()
  local maximum = json.encode({schema = 1, revision = math.maxinteger, session = 0, profile = seed})
  write(main, maximum)
  expectError("COUNTER_EXHAUSTED", current:save(seed, math.maxinteger))
  expectError("COUNTER_EXHAUSTED", current:beginSession())
  assert(read(main) == maximum)
  maximum = json.encode({schema = 1, revision = 1, session = math.maxinteger, profile = seed})
  write(main, maximum)
  expectError("COUNTER_EXHAUSTED", current:beginSession())
  assert(read(main) == maximum)
end

tests["main-missing"] = function()
  local current = saved()
  assert(os.remove(main))
  local restored = assert(current:load())
  assert(restored.revision == 2 and restored.session == 0 and restored.profile.actor.createStamp == 111)
end

tests["interrupt-after-recovery"] = function()
  local current = saved()
  write(main, "corrupt")
  local recovered = assert(current:load())
  assert(recovered.revision == 2 and recovered.session == 0 and recovered.profile.actor.createStamp == 111)
  local backupBefore = read(backup)
  local rename = os.rename
  os.rename = function(source, destination)
    if destination == main then return nil, "interrupted", 5 end
    return rename(source, destination)
  end
  recovered.profile.actor.createStamp = 222
  expectError("STORAGE_ERROR", current:save(recovered.profile, recovered.revision))
  assert(read(backup) == backupBefore)
end

tests["recover-after-restart"] = function()
  local current = store()
  local recovered = assert(current:load())
  assert(recovered.revision == 2 and recovered.session == 0 and recovered.profile.actor.createStamp == 111)
  recovered.profile.actor.createStamp = 333
  assert(current:save(recovered.profile, recovered.revision))
end

tests["reopen-after-repair"] = function()
  local state = assert(store():load())
  assert(state.revision == 3 and state.session == 0 and state.profile.actor.createStamp == 333)
end

tests["backup-rename-failure"] = function()
  local current = saved()
  local mainBefore, backupBefore = read(main), read(backup)
  local rename = os.rename
  os.rename = function(source, destination)
    if destination == backup then return nil, "permission denied", 13 end
    return rename(source, destination)
  end
  expectError("STORAGE_ERROR", current:beginSession())
  assert(read(main) == mainBefore and read(backup) == backupBefore)
end

local function interruptedWrite(operation)
  local current = saved()
  local mainBefore, backupBefore = read(main), read(backup)
  local open = io.open
  io.open = function(path, mode)
    if mode ~= "wb" then return open(path, mode) end
    local file = assert(open(path, mode))
    return {
      write = function(_, content)
        if operation == "write" then
          assert(file:write(content:sub(1, 4)))
          return nil, "short write", 5
        end
        return file:write(content)
      end,
      flush = function()
        if operation == "flush" then return nil, "flush failed", 5 end
        return file:flush()
      end,
      close = function()
        local closed = file:close()
        if operation == "close" then return nil, "close failed", 5 end
        return closed
      end,
    }
  end
  expectError("STORAGE_ERROR", current:beginSession())
  assert(read(main) == mainBefore and read(backup) == backupBefore)
end

tests["write-failure"] = function() interruptedWrite("write") end
tests["flush-failure"] = function() interruptedWrite("flush") end
tests["close-failure"] = function() interruptedWrite("close") end

tests["main-open-failure"] = function()
  local current = saved()
  local mainBefore, backupBefore = read(main), read(backup)
  local open = io.open
  io.open = function(path, mode)
    if path == main then return nil, "permission denied", 13 end
    return open(path, mode)
  end
  expectError("STORAGE_ERROR", current:load())
  expectError("STORAGE_ERROR", current:beginSession())
  io.open = open
  assert(read(main) == mainBefore and read(backup) == backupBefore)
end

tests["read-failure"] = function()
  local current = saved()
  local open = io.open
  io.open = function(path, mode)
    if path ~= main or mode ~= "rb" then return open(path, mode) end
    local file = assert(open(path, mode))
    return {
      read = function() return nil, "read error", 5 end,
      close = function() return file:close() end,
    }
  end
  expectError("STORAGE_ERROR", current:load())
end

tests["create-directory"] = function()
  expectError("STORAGE_ERROR", store():load())
  local calls = 0
  local current = PackedStore.new(root, json, seed, function(path)
    assert(path == directory)
    calls = calls + 1
    return os.rename(root .. "/directory-for-store", path)
  end)
  assert(current:load())
  assert(current:load() and calls == 1)
end

assert(tests[case], case)()
print("PACKED_STORE_OK " .. case)
