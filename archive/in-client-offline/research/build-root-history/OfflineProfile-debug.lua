local M = {}

local function storage_copy(value, seen)
  local kind = type(value)
  if kind ~= "table" then
    if kind == "nil" or kind == "number" or kind == "string" or kind == "boolean" then
      return value
    end
    error("存档包含不支持的类型：" .. kind)
  end
  seen = seen or {}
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
      result[index] = storage_copy(value[key], seen)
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
      result[key] = storage_copy(item, seen)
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
  return Json.encode(storage_copy(value))
end

local function decode_json(text)
  return storage_restore(Json.decode(text))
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

  local function ensureDirectory()
    CS.System.IO.Directory.CreateDirectory(root)
  end

  local function atomicWrite(text)
    ensureDirectory()
    CS.System.IO.File.WriteAllText(temporaryPath, text)
    local ok, err = pcall(function()
      if CS.System.IO.File.Exists(profilePath) then
        CS.System.IO.File.Copy(profilePath, backupPath, true)
      end
      CS.System.IO.File.Copy(temporaryPath, profilePath, true)
      CS.System.IO.File.Delete(temporaryPath)
    end)
    if not ok then
      CS.System.IO.File.Delete(temporaryPath)
      error(err)
    end
  end

  local function debugStep(value)
    local file = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_profile_steps.txt", "a")
    if file then
      file:write(value .. "\n")
      file:close()
    end
  end

  local function readEnvelope(path)
    debugStep("exists " .. path)
    if not CS.System.IO.File.Exists(path) then
      return nil
    end
    debugStep("read")
    local text = CS.System.IO.File.ReadAllText(path)
    debugStep("bytes " .. tostring(#text))
    local without, replacements = text:gsub(',"localMail":%b{}', '')
    debugStep("without-localMail " .. tostring(replacements))
    local skipped = decode_json(without)
    debugStep("without-decoded " .. tostring(skipped ~= nil))
    local envelope = decode_json(text)
    debugStep("decoded")
    validate_envelope(envelope)
    debugStep("validated")
    return envelope
  end

  function store.load()
    if currentEnvelope then
      return clone(currentEnvelope.profile)
    end
    local ok, envelope = pcall(readEnvelope, profilePath)
    if ok and envelope then
      debugStep("clone-envelope")
      currentEnvelope = clone(envelope)
      debugStep("clone-profile")
      return clone(envelope.profile)
    end
    local backupOk, backup = pcall(readEnvelope, backupPath)
    if backupOk and backup then
      currentEnvelope = clone(backup)
      return clone(backup.profile)
    end
    if currentEnvelope then
      return clone(currentEnvelope.profile)
    end
    return nil
  end

  function store.load_backup()
    local envelope = readEnvelope(backupPath)
    if envelope then
      return clone(envelope.profile)
    end
    return nil
  end

  function store.save(profile)
    validate_profile(profile)
    local revision = currentEnvelope and currentEnvelope.revision + 1 or 1
    local envelope = {
      schema_version = 1,
      revision = revision,
      saved_at = os.time(),
      profile = clone(profile)
    }
    validate_envelope(envelope)
    atomicWrite(encode_storage(envelope))
    currentEnvelope = clone(envelope)
    return revision
  end

  function store.revision()
    if not currentEnvelope then
      store.load()
    end
    return currentEnvelope and currentEnvelope.revision or 0
  end

  function store.export_text()
    if not currentEnvelope then
      store.load()
    end
    if not currentEnvelope then
      error("没有可导出的存档")
    end
    return encode_storage(currentEnvelope)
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
    if not currentEnvelope then
      store.load()
    end
    if not currentEnvelope then
      error("没有可结算的存档")
    end
    key = tostring(key)
    local battleKey = key:match("^battle:(.+)$")
    local previous = clone(currentEnvelope)
    local profile = clone(currentEnvelope.profile)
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
      currentEnvelope = previous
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
