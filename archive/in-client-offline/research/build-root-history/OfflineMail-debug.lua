local M = {}

local MAIL_UID = 9007199254740993

local function debugStep(value)
  local file = io.open(CS.UnityEngine.Application.persistentDataPath .. "/offline_mail_steps.txt", "a")
  if file then
    file:write(value .. "\n")
    file:close()
  end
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

local function loadDefinition(loader)
  if loader then
    return loader()
  end
  local path = CS.UnityEngine.Application.persistentDataPath .. "/StarfallOffline/local-mail.json"
  local file, openError = io.open(path, "rb")
  if not file then
    error("无法读取本地资源邮件配置：" .. tostring(openError))
  end
  local text = file:read("a")
  file:close()
  if #text > 65536 then
    error("本地资源邮件配置过大")
  end
  return require("Json").decode(text)
end

local function validateDefinition(definition)
  if type(definition) ~= "table" or definition.version ~= 1 then
    error("本地资源邮件配置版本无效")
  end
  if type(definition.id) ~= "string" or #definition.id > 128
      or not definition.id:match("^[%w_%-]+$") then
    error("本地资源邮件标识无效")
  end
  for _, field in ipairs({"title", "senderName", "content"}) do
    if type(definition[field]) ~= "string" or #definition[field] == 0 then
      error("本地资源邮件缺少 " .. field)
    end
  end
  if type(definition.items) ~= "table" or #definition.items < 1 or #definition.items > 64 then
    error("本地资源邮件物品数量无效")
  end
  local items = {}
  local used = {}
  local attachment = {}
  for _, entry in ipairs(definition.items) do
    if type(entry) ~= "table" or type(entry.itemId) ~= "number" or entry.itemId % 1 ~= 0
        or type(entry.count) ~= "number" or entry.count % 1 ~= 0 or entry.count < 1 then
      error("本地资源邮件物品字段无效")
    end
    local config = TableData.GetConfig(entry.itemId, "BaseItem")
    if not config then
      error("本地资源邮件物品不存在：" .. tostring(entry.itemId))
    end
    if used[entry.itemId] then
      error("本地资源邮件物品重复：" .. tostring(entry.itemId))
    end
    used[entry.itemId] = true
    if config.mail_limit and entry.count > config.mail_limit then
      error("本地资源邮件物品超过上限：" .. tostring(entry.itemId))
    end
    table.insert(items, {itemId = entry.itemId, count = entry.count})
    table.insert(attachment, string.format("1:%d:%d", entry.itemId, entry.count))
  end
  local result = clone(definition)
  result.items = items
  result.attachment = table.concat(attachment, "|")
  return result
end

local function allocateItemUid(profile)
  local nextUid = math.tointeger(profile.nextItemUid or 100000)
  if not nextUid then
    error("存档 nextItemUid 无效")
  end
  local used = {}
  for _, item in ipairs(profile.items or {}) do
    used[tostring(item.itemUid)] = true
  end
  repeat
    nextUid = nextUid + 1
  until not used[tostring(nextUid)]
  profile.nextItemUid = nextUid
  return nextUid
end

local function grantItem(profile, entry)
  local config = TableData.GetConfig(entry.itemId, "BaseItem")
  for _, item in ipairs(profile.items or {}) do
    if item.itemId == entry.itemId then
      if config.mail_limit and (item.count or 0) + entry.count > config.mail_limit then
        error("资源超过邮件上限：" .. tostring(entry.itemId))
      end
      item.count = (item.count or 0) + entry.count
      return item
    end
  end
  profile.items = profile.items or {}
  local item = {
    itemUid = allocateItemUid(profile),
    uin = profile.actor.uin,
    itemId = entry.itemId,
    count = entry.count,
    expireStamp = 0,
  }
  table.insert(profile.items, item)
  return item
end

function M.new(store, loader)
  if type(store) ~= "table" or type(store.load) ~= "function"
      or type(store.save) ~= "function" or type(store.settle_once) ~= "function" then
    error("OfflineMail 需要带事务的存档 store")
  end
  if loader ~= nil and type(loader) ~= "function" then
    error("OfflineMail 配置加载器必须是函数")
  end
  local mail = {handlers = {}, localSimulation = true}

  local function state(profile)
    local current = profile.localMail
    if not current or current.localSimulation ~= true then
      error("本地资源邮件存档缺少 localSimulation 标记")
    end
    if current.mailUid ~= MAIL_UID then
      error("本地资源邮件 UID 无效")
    end
    return current
  end

  local function syncCache(infos)
    if type(MailData) ~= "table" then
      return
    end
    MailData.mails = MailData.mails or {}
    local byUid = {}
    local present = {}
    for _, info in ipairs(infos) do
      byUid[tostring(info.mailUid)] = info
      present[tostring(info.mailUid)] = true
    end
    for index, info in ipairs(MailData.mails) do
      local replacement = byUid[tostring(info.mailUid)]
      if replacement then
        MailData.mails[index] = replacement
        byUid[tostring(info.mailUid)] = nil
      end
    end
    for _, info in pairs(byUid) do
      table.insert(MailData.mails, info)
    end
    for index = #MailData.mails, 1, -1 do
      if MailData.mails[index].mailUid == MAIL_UID and not present[tostring(MAIL_UID)] then
        table.remove(MailData.mails, index)
      end
    end
  end

  local function installUi()
    if mail.uiInstalled then
      return
    end
    mail.uiInstalled = true
    local originalRequire = require
    require = function(name)
      local module = originalRequire(name)
      if name == "MailData" then
        syncCache(mail.handlers.GetAllMailsReq({mailSeq = 0}).mails)
      end
      return module
    end
  end

  function mail.initialize_profile()
    debugStep("installUi")
    installUi()
    debugStep("definition")
    local definition = validateDefinition(loadDefinition(loader))
    debugStep("load-profile")
    local profile = store.load()
    debugStep("profile-loaded")
    if not profile or not profile.actor then
      error("没有可初始化的本地资源邮件存档")
    end
    if not profile.localMail then
      profile.localMail = {
        localSimulation = true,
        mailUid = MAIL_UID,
        identify = definition.id,
        title = definition.title,
        senderName = definition.senderName,
        content = definition.content,
        attachment = definition.attachment,
        sendStamp = os.time(),
        expireStamp = -1,
        read = false,
        fetched = false,
        deleted = false,
        items = clone(definition.items),
        rewards = {},
      }
    end
    debugStep("state")
    local current = state(profile)
    debugStep("state-ok")
    if current.identify ~= definition.id then
      error("本地资源邮件标识已变化，需明确迁移，不能重复发放")
    end
    current.read = current.read == true
    current.fetched = current.fetched == true
    current.deleted = current.deleted == true
    current.rewards = current.rewards or {}
    debugStep("save")
    store.save(profile)
    debugStep("saved")
    return current
  end

  local function mailInfo(current)
    return {
      mailUid = current.mailUid,
      identify = current.identify,
      title = current.title,
      senderName = current.senderName,
      content = current.content,
      attachment = current.attachment,
      sendStamp = current.sendStamp,
      expireStamp = current.expireStamp,
      globalSeq = 0,
      canDelete = current.fetched,
      fetched = current.fetched,
      read = current.read,
      cliParse = false,
      senderParams = {},
      titleParams = {},
      contentParams = {},
      canPrior = false,
      extra = "",
    }
  end

  mail.handlers.GetAllMailsReq = function(_msg)
    local current = state(store.load())
    local response = {mailSeq = 1, mails = current.deleted and {} or {mailInfo(current)}}
    syncCache(response.mails)
    return response
  end

  mail.handlers.MarkMailReadReq = function(msg)
    if type(msg) ~= "table" or msg.mailUid ~= MAIL_UID then
      error("本地资源邮件不存在：" .. tostring(msg and msg.mailUid))
    end
    local profile = store.load()
    local current = state(profile)
    if current.deleted then
      error("本地资源邮件已删除")
    end
    if not current.read then
      current.read = true
      store.save(profile)
    end
    return {}
  end

  mail.handlers.FetchMailAttachmentReq = function(msg)
    if type(msg) ~= "table" or type(msg.mailUid) ~= "number"
        or msg.mailUid % 1 ~= 0 or msg.mailUid < 0 then
      error("本地资源邮件 UID 无效")
    end
    local all = msg.mailUid == 0
    if not all and msg.mailUid ~= MAIL_UID then
      error("本地资源邮件不存在：" .. tostring(msg.mailUid))
    end
    local current = state(store.load())
    if current.deleted and not all then
      error("本地资源邮件已删除")
    end
    if all and (current.deleted or current.fetched) then
      return {fetchedUidLst = {}, items = {}}
    end
    local key = "mail:FetchMailAttachmentReq:" .. tostring(MAIL_UID)
    local _, response = store.settle_once(key, function(profile)
      local saved = state(profile)
      if saved.deleted then
        error("本地资源邮件已删除")
      end
      local fetched = {}
      if not saved.fetched then
        local drops = {}
        for _, entry in ipairs(saved.items) do
          local item = grantItem(profile, entry)
          table.insert(drops, {
            tupleType = 1,
            itemId = entry.itemId,
            count = entry.count,
            uid = item.itemUid,
          })
        end
        saved.rewards = drops
        saved.fetched = true
        saved.read = true
        table.insert(fetched, MAIL_UID)
      end
      return {fetchedUidLst = fetched, items = clone(saved.rewards)}
    end)
    return response
  end

  mail.handlers.DeleteMailReq = function(msg)
    if type(msg) ~= "table" or msg.mailUid ~= MAIL_UID then
      error("本地资源邮件不存在：" .. tostring(msg and msg.mailUid))
    end
    local profile = store.load()
    local current = state(profile)
    if not current.fetched then
      error("未领取资源不能删除这封邮件")
    end
    if not current.deleted then
      current.deleted = true
      store.save(profile)
    end
    return {}
  end

  return mail
end

return M
