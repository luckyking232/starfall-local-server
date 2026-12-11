local Store = {}
local pollInterval, ackTimeout = 0.02, 5
local windows = package.config:sub(1, 1) == "\\"
local missingFile = 2
local serial = 0
local inFlight = false

local function startupNonce()
  local random = io.open("/dev/urandom", "rb")
  if random then
    local bytes = random:read(16)
    random:close()
    if bytes and #bytes == 16 then
      return (bytes:gsub(".", function(value) return ("%02x"):format(value:byte()) end))
    end
  end
  -- The desktop test runner has no /dev/urandom.
  return ("%x-%x-%s"):format(os.time(), math.floor(os.clock() * 1000000), tostring({}):match("%x+$") or "lua")
end

local nonce = startupNonce()

local function publish(path, temporary, payload)
  local file = io.open(temporary, "wb")
  if not file then return false end
  local written = file:write(payload)
  local closed = file:close()
  if written and closed then
    -- POSIX rename replaces the old path atomically. Windows CRT needs the
    -- old destination cleared before publishing the complete temporary file.
    local canRename = true
    if windows then
      local removed, _, code = os.remove(path)
      canRename = removed or code == missingFile
    end
    if canRename and os.rename(temporary, path) then return true end
  end
  os.remove(temporary)
  return false
end

local function readObject(path, json)
  local file, _, code = io.open(path, "rb")
  if not file then return nil, code == missingFile and "MISSING" or "IO" end
  local content = file:read("a")
  local closed = file:close()
  if not content or not closed then return nil, "IO" end
  local decoded, value = pcall(json.decode, content)
  if not decoded or not json.isObject(value) then return nil, "INVALID" end
  return value
end

local function errorCode(value, fallback)
  if type(value) == "string" and value:match("^[A-Z][A-Z0-9_]*$") then return value end
  return fallback
end

function Store.new(root, json, pause)
  json = json or require("StandaloneJson")
  pause = pause or coroutine.yield
  local store = {}
  local directory = root .. "/StarfallStandalone/"
  local requestPath = directory .. "bridge-request.json"
  local requestPendingPath = directory .. "bridge-request.pending"
  local ackPath = directory .. "bridge-ack.json"
  local responsePath = directory .. "bridge-response.json"

  local function elapsed()
    return CS.UnityEngine.Time.realtimeSinceStartup
  end

  local function waitForAck(id)
    local deadline = elapsed() + ackTimeout
    local staleAck = false
    while elapsed() < deadline do
      local ack, failure = readObject(ackPath, json)
      if ack then
        if type(ack.id) ~= "string" or #ack.id == 0 then return nil, "BRIDGE_ACK_INVALID" end
        if ack.id == id then
          if ack.ok == true then return true end
          if ack.ok == false then return nil, errorCode(ack.error, "BRIDGE_ACK_INVALID") end
          return nil, "BRIDGE_ACK_INVALID"
        end
        staleAck = true
      elseif failure ~= "MISSING" then
        return nil, "BRIDGE_ACK_" .. failure
      end
      pause(pollInterval)
    end
    return nil, staleAck and "BRIDGE_ACK_MISMATCH" or "BRIDGE_ACK_TIMEOUT"
  end

  local function complete(id, payload)
    if not publish(requestPath, requestPendingPath, payload) then return nil, "BRIDGE_REQUEST_IO" end
    local committed, failure = waitForAck(id)
    if not committed then return nil, failure end
    local response, responseFailure = readObject(responsePath, json)
    if not response then return nil, "BRIDGE_RESPONSE_" .. responseFailure end
    if response.id ~= id then return nil, "BRIDGE_RESPONSE_INVALID" end
    if response.ok == false then return nil, errorCode(response.error, "BRIDGE_RESPONSE_INVALID") end
    if response.ok ~= true or not json.isObject(response.profile)
        or math.type(response.revision) ~= "integer" or response.revision < 1
        or math.type(response.session) ~= "integer" or response.session < 0 then
      return nil, "BRIDGE_RESPONSE_INVALID"
    end
    return response
  end

  local function exchange(op, profile, revision)
    if inFlight then return nil, "BRIDGE_BUSY" end
    serial = serial + 1
    local id = nonce .. "-" .. tostring(serial)
    local encoded, payload = pcall(json.encode, {id = id, op = op, profile = profile, expectedRevision = revision})
    if not encoded then return nil, "INVALID_PROFILE" end
    inFlight = true
    local ok, response, reason = pcall(complete, id, payload)
    inFlight = false
    if not ok then return nil, "BRIDGE_IO" end
    return response, reason
  end

  function store:load()
    return exchange("load")
  end

  function store:beginSession()
    return exchange("beginSession")
  end

  function store:save(profile, revision)
    if type(profile) ~= "table" or math.type(revision) ~= "integer" or revision < 1 then
      return nil, "INVALID_PROFILE"
    end
    return exchange("save", profile, revision)
  end

  return store
end

return Store
