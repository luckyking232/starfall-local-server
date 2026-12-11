local Store = {}
local bridgeClass = "dev.fallstar.standalone.NativeBridge"
local serial = 0

local function nativeDispatch(payload)
  local bridge = CS.UnityEngine.AndroidJavaClass(bridgeClass)
  local ok = pcall(function() bridge:CallStatic("dispatch", payload) end)
  bridge:Dispose()
  return ok
end

function Store.new(root, json)
  json = json or require("StandaloneJson")
  local store = {}
  local responsePath = root .. "/StarfallStandalone/bridge-response.json"

  local function exchange(op, profile, revision)
    serial = serial + 1
    local id = tostring(os.time()) .. "-" .. tostring(serial) .. "-" .. tostring({})
    local encoded, payload = pcall(json.encode, {id = id, op = op, profile = profile, expectedRevision = revision})
    if not encoded then return nil, "INVALID_PROFILE" end
    local invoked, dispatched = pcall(nativeDispatch, payload)
    if not invoked or not dispatched then return nil, "BRIDGE_DISPATCH_FAILED" end
    local file = io.open(responsePath, "rb")
    if not file then return nil, "BRIDGE_RESPONSE_MISSING" end
    local data = file:read("a")
    file:close()
    local decoded, response = pcall(json.decode, data)
    if not decoded or not json.isObject(response) or response.id ~= id then
      return nil, "BRIDGE_RESPONSE_INVALID"
    end
    if response.ok == false and type(response.error) == "string" and response.error:match("^[A-Z][A-Z0-9_]*$") then
      return nil, response.error
    end
    if response.ok ~= true or not json.isObject(response.profile)
        or math.type(response.revision) ~= "integer" or response.revision < 1
        or math.type(response.session) ~= "integer" or response.session < 0 then
      return nil, "BRIDGE_RESPONSE_INVALID"
    end
    return response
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
