local PackedStore = {}
local schema = 1
local missingFile = 2 -- ENOENT on Android

local function isCounter(value)
  return math.type(value) == "integer" and value >= 0
end

local function decodeSnapshot(json, content, validateProfile)
  local ok, envelope = pcall(json.decode, content)
  if not ok or not json.isObject(envelope) or math.type(envelope.schema) ~= "integer"
      or envelope.schema ~= schema or not isCounter(envelope.revision)
      or not isCounter(envelope.session) or not json.isObject(envelope.profile) then
    return nil
  end
  if validateProfile ~= nil then
    local checked, valid = pcall(validateProfile, envelope.profile)
    if not checked or valid ~= true then return nil end
  end
  return {revision = envelope.revision, session = envelope.session, profile = envelope.profile}
end

local function readSnapshot(json, path, validateProfile)
  local file, _, errno = io.open(path, "rb")
  if not file then return nil, errno == missingFile and "missing" or "io" end
  local content = file:read("a")
  local closed = file:close()
  if not content or not closed then return nil, "io" end
  local snapshot = decodeSnapshot(json, content, validateProfile)
  if not snapshot then return nil, "invalid" end
  return snapshot, nil, content
end

local function publish(path, content)
  local pending = path .. ".pending"
  local file = io.open(pending, "wb")
  if not file then return nil end
  local written = file:write(content)
  local flushed = written and file:flush()
  local closed = file:close()
  if not flushed or not closed then return nil end
  -- Both paths are in the same directory. Android rename replaces atomically.
  return os.rename(pending, path)
end

function PackedStore.new(root, json, seed, makeDirectory, validateProfile)
  json = json or require("StandaloneJson")
  local store = {}
  local directory = root .. "/StarfallStandalone"
  local mainPath = directory .. "/profile.json"
  local backupPath = directory .. "/profile.backup.json"

  local function readCurrent()
    local current, mainFailure, mainBytes = readSnapshot(json, mainPath, validateProfile)
    if current then return current, nil, mainBytes end
    if mainFailure == "io" then return nil, "STORAGE_ERROR" end
    local backup, backupFailure = readSnapshot(json, backupPath, validateProfile)
    if backup then return backup end
    if backupFailure == "io" then return nil, "STORAGE_ERROR" end
    if mainFailure == "missing" and backupFailure == "missing" then
      return nil, "PROFILE_UNINITIALIZED"
    end
    return nil, "STORAGE_INVALID_PROFILE"
  end

  local function commit(revision, session, profile, previousMain, invalidCode, initialize)
    local ok, content = pcall(json.encode, {schema = schema, revision = revision, session = session, profile = profile})
    local snapshot = ok and decodeSnapshot(json, content, validateProfile)
    if not snapshot then return nil, invalidCode end
    if initialize and makeDirectory then
      local made, available = pcall(makeDirectory, directory)
      if not made or not available then return nil, "STORAGE_ERROR" end
    end
    -- A previous main is eligible for rotation only after it was validated.
    -- Recovery from backup leaves that copy in place through main publication.
    if previousMain and not publish(backupPath, previousMain) then return nil, "STORAGE_ERROR" end
    if not publish(mainPath, content) then return nil, "STORAGE_ERROR" end
    return snapshot
  end

  function store:load(isCurrent)
    if isCurrent and not isCurrent() then return nil, "BRIDGE_READY_CANCELLED" end
    local current, failure = readCurrent()
    if failure == "PROFILE_UNINITIALIZED" then
      return commit(1, 0, seed, nil, "SEED_INVALID", true)
    end
    return current, failure
  end

  function store:save(profile, expectedRevision)
    if type(profile) ~= "table" or not isCounter(expectedRevision) then return nil, "INVALID_PROFILE" end
    local current, failure, previousMain = readCurrent()
    if not current then return nil, failure end
    if current.revision ~= expectedRevision then return nil, "REVISION_CONFLICT" end
    if current.revision == math.maxinteger then return nil, "COUNTER_EXHAUSTED" end
    return commit(current.revision + 1, current.session, profile, previousMain, "INVALID_PROFILE")
  end

  function store:beginSession()
    local current, failure, previousMain = readCurrent()
    if not current then return nil, failure end
    if current.revision == math.maxinteger or current.session == math.maxinteger then
      return nil, "COUNTER_EXHAUSTED"
    end
    return commit(current.revision + 1, current.session + 1, current.profile, previousMain, "STORAGE_INVALID_PROFILE")
  end

  return store
end

return PackedStore
