local M = {}
local decodeStorage = require("OfflineJson").decode

local function storage_copy(value, encoding)
  local kind = type(value)
  if kind ~= "table" then
    if kind == "number" then
      if not (value > -math.huge and value < math.huge) then
        encoding.hasNonFiniteNumber = true
      end
      return value
    end
    if kind == "nil" or kind == "string" or kind == "boolean" then
      return value
    end
    error("存档包含不支持的类型：" .. kind)
  end
  local seen = encoding.ancestors
  if seen[value] then
    error("存档包含循环引用")
  end
  seen[value] = true
  local result = {}
  local indices = {}
  local array = true
  for key in pairs(value) do
    if type(key) ~= "number" or key < 1 or key % 1 ~= 0 then
      array = false
      break
    end
    table.insert(indices, key)
  end
  if array then
    table.sort(indices)
    for index, key in ipairs(indices) do
      if key ~= index then
        array = false
        break
      end
    end
  end
  if array then
    for index, key in ipairs(indices) do
      result[index] = storage_copy(value[key], encoding)
    end
  else
    for key, item in pairs(value) do
      if type(key) == "number" then
        if key % 1 ~= 0 then
          error("存档包含非整数数字键")
        end
        key = "@n:" .. tostring(key)
      elseif type(key) == "string" then
        if key:sub(1, 1) == "@" then
          key = "@s:" .. key
        end
      else
        error("存档包含不支持的键类型：" .. type(key))
      end
      result[key] = storage_copy(item, encoding)
    end
  end
  seen[value] = nil
  return result
end

local function storage_restore(value)
  if type(value) ~= "table" then
    return value
  end
  local result = {}
  for key, item in pairs(value) do
    if type(key) == "string" then
      local digits = key:match("^@n:(-?%d+)$")
      if digits then
        local number = tonumber(digits)
        if type(number) ~= "number" or tostring(number) ~= digits then
          error("存档数字键无效")
        end
        key = number
      elseif key:sub(1, 3) == "@s:" then
        key = key:sub(4)
      end
    end
    result[key] = storage_restore(item)
  end
  return result
end

local function encode_storage(value)
  local encoding = {ancestors = {}}
  local text = Json.encode(storage_copy(value, encoding))
  return text, not encoding.hasNonFiniteNumber
end

local function decode_json(text)
  return storage_restore(decodeStorage(text))
end

local function clone(value, seen)
  if type(value) ~= "table" then
    return value
  end
  seen = seen or {}
  if seen[value] then
    return seen[value]
  end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do
    result[clone(key, seen)] = clone(item, seen)
  end
  return result
end

local function validate_profile(profile)
  if type(profile) ~= "table" or type(profile.actor) ~= "table" then
    error("存档缺少 actor")
  end
  local uin = profile.actor.uin
  if type(uin) ~= "number" and type(uin) ~= "string" then
    error("存档 actor.uin 无效")
  end
end

local function validate_envelope(envelope)
  if type(envelope) ~= "table" or envelope.schema_version ~= 1 then
    error("存档 schema_version 不受支持")
  end
  if type(envelope.revision) ~= "number" or envelope.revision < 1 then
    error("存档 revision 无效")
  end
  validate_profile(envelope.profile)
end

function M.new_store(slot)
  if type(slot) ~= "string" or not slot:match("^[%w_%-]+$") then
    error("存档槽位名称无效")
  end
  local store = {}
  local root = Application.persistentDataPath .. "/StarfallOffline/" .. slot
  local profilePath = root .. "/profile.json"
  local backupPath = root .. "/profile.json.bak"
  local temporaryPath = root .. "/profile.json.tmp"
  local currentEnvelope = nil
  local verifiedPrimaryText = nil

  local function decodeEnvelope(text)
    local envelope = decode_json(text)
    validate_envelope(envelope)
    return envelope
  end

  local function readEnvelope(path)
    if not CS.System.IO.File.Exists(path) then
      return nil
    end
    local text = CS.System.IO.File.ReadAllText(path)
    return decodeEnvelope(text), text
  end

  local function atomicWrite(text, finiteNumbers)
    local ok, err = pcall(function()
      CS.System.IO.Directory.CreateDirectory(root)
      CS.System.IO.File.WriteAllText(temporaryPath, text)
      if CS.System.IO.File.Exists(profilePath) then
        local primaryText = CS.System.IO.File.ReadAllText(profilePath)
        -- A damaged primary must never replace the last valid backup.
        if (verifiedPrimaryText and primaryText == verifiedPrimaryText) or pcall(decodeEnvelope, primaryText) then
          CS.System.IO.File.Copy(profilePath, backupPath, true)
        end
      end
      CS.System.IO.File.Copy(temporaryPath, profilePath, true)
    end)
    pcall(function()
      CS.System.IO.File.Delete(temporaryPath)
    end)
    if not ok then
      -- The next read must recover from disk using the same rules as a restart.
      currentEnvelope = nil
      error(err, 0)
    end
    -- The game encoder can emit non-finite numbers or raw control bytes that the
    -- storage decoder rejects. Preserve write behavior without trusting that output.
    verifiedPrimaryText = text
  end

  local function loadCurrentEnvelope()
    if currentEnvelope then
      return currentEnvelope
    end
    local ok, envelope, primaryText = pcall(readEnvelope, profilePath)
    verifiedPrimaryText = ok and primaryText or nil
    if not ok or not envelope then
      ok, envelope = pcall(readEnvelope, backupPath)
    end
    if ok then
      currentEnvelope = envelope
    end
    return currentEnvelope
  end

  function store.load()
    local envelope = loadCurrentEnvelope()
    return envelope and clone(envelope.profile)
  end

  function store.load_backup()
    local envelope = readEnvelope(backupPath)
    if envelope then
      return clone(envelope.profile)
    end
    return nil
  end

  function store.save(profile)
    local ok, revision = pcall(function()
      validate_profile(profile)
      local previous = loadCurrentEnvelope()
      local envelope = {
        schema_version = 1,
        revision = previous and previous.revision + 1 or 1,
        saved_at = os.time(),
        profile = clone(profile)
      }
      validate_envelope(envelope)
      atomicWrite(encode_storage(envelope))
      -- The envelope owns the cloned input, and only profile copies leave the store.
      currentEnvelope = envelope
      return envelope.revision
    end)
    if not ok then
      verifiedPrimaryText = nil
      error(revision, 0)
    end
    return revision
  end

  function store.revision()
    local envelope = loadCurrentEnvelope()
    return envelope and envelope.revision or 0
  end

  function store.export_text()
    local envelope = loadCurrentEnvelope()
    if not envelope then
      error("没有可导出的存档")
    end
    local text = encode_storage(envelope)
    return text
  end

  function store.import_text(text)
    local ok, envelopeOrError = pcall(function()
      local envelope = decode_json(text)
      validate_envelope(envelope)
      atomicWrite(encode_storage(envelope))
      currentEnvelope = clone(envelope)
      return true
    end)
    if not ok then
      verifiedPrimaryText = nil
      return false, tostring(envelopeOrError)
    end
    return true, nil
  end

  local settling = false

  function store.settle_once(key, mutator)
    if (type(key) ~= "string" and type(key) ~= "number") or tostring(key):match("^%s*$") then
      error("事务 key 不能为空")
    end
    if type(mutator) ~= "function" then
      error("事务 mutator 必须是函数")
    end
    if settling then
      error("事务不能嵌套")
    end
    local envelope = loadCurrentEnvelope()
    if not envelope then
      error("没有可结算的存档")
    end
    key = tostring(key)
    local battleKey = key:match("^battle:(.+)$")
    local profile = clone(envelope.profile)
    profile.processed_transactions = profile.processed_transactions or {}
    profile.processed_battles = profile.processed_battles or {}
    local receipt = profile.processed_transactions[key]
    if receipt or battleKey and profile.processed_battles[battleKey] then
      return false, clone(receipt and receipt.result)
    end
    settling = true
    local ok, resultOrError = pcall(function()
      local result = mutator(profile)
      profile.processed_transactions[key] = {settled_at = os.time(), result = clone(result)}
      if battleKey then
        profile.processed_battles[battleKey] = clone(profile.processed_transactions[key])
      end
      store.save(profile)
      return result
    end)
    settling = false
    if not ok then
      error(resultOrError)
    end
    return true, clone(resultOrError)
  end

  function store.settle_battle(seqId, mutator)
    if seqId == nil or tostring(seqId) == "" then
      error("战斗 seqId 不能为空")
    end
    return store.settle_once("battle:" .. tostring(seqId), mutator)
  end

  return store
end

return M
