local root = arg[1]
local game = arg[2]
package.path = game .. "/?.lua;" .. root .. "/patches/lua/?.lua;" .. package.path
TableData = require("TableData")
Proto = require("Proto")

local UID = 9007199254740993
local function clone(value, seen)
  if type(value) ~= "table" then return value end
  seen = seen or {}
  if seen[value] then return seen[value] end
  local result = {}
  seen[value] = result
  for key, item in pairs(value) do result[clone(key, seen)] = clone(item, seen) end
  return result
end
local function assertEqual(actual, expected, message)
  if actual ~= expected then
    error((message or "assertion failed") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
  end
end
local function assertTrue(value, message)
  if value ~= true then error((message or "expected true") .. ": " .. tostring(value), 2) end
end
local function balance(profile, itemId)
  for _, item in ipairs(profile.items) do
    if item.itemId == itemId then return item.count end
  end
  return 0
end
local saved = {
  actor = {uin = 54321001, level = 21},
  items = {{itemUid = 1, uin = 54321001, itemId = 21000001, count = 2170, expireStamp = 0}},
  nextItemUid = 100000,
}
local revision = 0
local store = {}
store.load = function() return clone(saved) end
store.save = function(profile)
  saved = clone(profile)
  revision = revision + 1
  return revision
end
store.revision = function() return revision end
store.settle_once = function(key, mutator)
  key = tostring(key)
  saved.processed_transactions = saved.processed_transactions or {}
  local receipt = saved.processed_transactions[key]
  if receipt then return false, clone(receipt.result) end
  local previous = clone(saved)
  local ok, result = pcall(function()
    local value = mutator(saved)
    saved.processed_transactions[key] = {settled_at = 1, result = clone(value)}
    store.save(saved)
    return value
  end)
  if not ok then
    saved = previous
    error(result)
  end
  return true, result
end

local definition = {
  version = 1,
  id = "offline-test-pack",
  title = "本地测试补给",
  senderName = "单机离线补给",
  content = "本地免费发放，非充值、非线上邮件。",
  items = {{itemId = 21000002, count = 120}, {itemId = 21100001, count = 10}},
}
local function loader() return clone(definition) end
local mail = require("OfflineMail").new(store, loader)
mail.initialize_profile()
assertEqual(saved.localMail.localSimulation, true, "local mail state is marked")
assertEqual(saved.localMail.fetched, false, "mail starts unclaimed")
assertEqual(saved.localMail.attachment, "1:21000002:120|1:21100001:10", "real attachment format")
local response = mail.handlers.GetAllMailsReq({mailSeq = 0})
assertEqual(response.mailSeq, 1, "mail sequence is stable")
assertEqual(#response.mails, 1, "one local resource mail")
local info = response.mails[1]
assertEqual(info.mailUid, UID, "local mail uid")
assertEqual(info.identify, definition.id, "local mail identifier")
assertEqual(info.title, definition.title, "local title")
assertEqual(info.canDelete, false, "unclaimed resources cannot be discarded")
assertEqual(info.fetched, false, "mail is pending")
assertEqual(info.read, false, "mail starts unread")
assertEqual(info.cliParse, false, "local text is not an official localization id")
assertEqual(info.extra, "", "no fabricated attachment extra")

local listeners = {}
Net = {AddListener = function(name, callback) listeners[name] = callback end}
require("MailData")
GetItemTips = {Show = function(items) GetItemTips.lastItems = items end}
RedDotMgr = {UpdateNode = function() end}
RED_DOT_DATA_TYPE = {MAIL = "mail"}
UIMgr = {SendWindowMessage = function() end}
WindowMsgEnum = {Mail = {REFRESH_LIST = "refresh"}}
WinResConfig = {MailWindow = {name = "MailWindow"}}
require("MailService")
MailService.Init()
listeners[Proto.MsgName.GetAllMailsRsp](response)
assertEqual(MailData.mails[1].mailUid, UID, "original mail list accepts local mail")
local originalMailWindow = require("MailWindow")
originalMailWindow.SortMail()
assertEqual(#MailData.mails, 1, "original window sorting must keep the permanent local mail")

local beforeDelete = revision
local ok = pcall(mail.handlers.DeleteMailReq, {mailUid = UID})
assertEqual(ok, false, "pending mail cannot be deleted")
assertEqual(revision, beforeDelete, "rejected delete is not persisted")
mail.handlers.MarkMailReadReq({mailUid = UID})
assertEqual(saved.localMail.read, true, "read state is saved")
assertEqual(revision, beforeDelete + 1, "first read is persisted once")
mail.handlers.MarkMailReadReq({mailUid = UID})
assertEqual(revision, beforeDelete + 1, "same read is not persisted twice")

local result = mail.handlers.FetchMailAttachmentReq({mailUid = 0})
assertEqual(#result.fetchedUidLst, 1, "all-get claims the local mail")
assertEqual(result.fetchedUidLst[1], UID, "claimed uid")
assertEqual(#result.items, 2, "two configured resource drops")
assertEqual(result.items[1].tupleType, 1, "source crystal is an item tuple")
assertEqual(result.items[1].itemId, 21000002, "source crystal id")
assertEqual(result.items[1].count, 120, "source crystal count")
assertEqual(result.items[1].uid, 100001, "first new item uid")
assertEqual(result.items[2].itemId, 21100001, "gacha ticket id")
assertEqual(result.items[2].count, 10, "gacha ticket count")
assertEqual(result.items[2].uid, 100002, "second new item uid")
assertEqual(balance(saved, 21000002), 120, "source crystal is really granted")
assertEqual(balance(saved, 21100001), 10, "tickets are really granted")
assertEqual(balance(saved, 21000001), 2170, "opal is not confused with source crystal")
assertEqual(saved.localMail.fetched, true, "claim is persisted")
assertTrue(saved.processed_transactions["mail:FetchMailAttachmentReq:" .. tostring(UID)] ~= nil,
  "claim has a persistent transaction")
listeners[Proto.MsgName.FetchMailAttachmentRsp](result)
assertEqual(MailData.GetMailInfoByUid(UID).fetched, true, "original fetch response marks the mail claimed")
assertEqual(GetItemTips.lastItems[1].itemId, 21000002, "original reward dialog receives source crystal")

local replay = mail.handlers.FetchMailAttachmentReq({mailUid = UID})
assertEqual(balance(saved, 21000002), 120, "single-mail replay cannot double the grant")
assertEqual(balance(saved, 21100001), 10, "single-mail replay cannot double tickets")
assertEqual(replay.items[1].uid, result.items[1].uid, "replay returns the original receipt")
local allReplay = mail.handlers.FetchMailAttachmentReq({mailUid = 0})
assertEqual(#allReplay.fetchedUidLst, 0, "all-get has nothing left to claim")
assertEqual(#allReplay.items, 0, "all-get replay grants nothing")

local restarted = require("OfflineMail").new(store, loader)
restarted.initialize_profile()
local restored = restarted.handlers.GetAllMailsReq({mailSeq = 0})
assertEqual(restored.mails[1].fetched, true, "restart preserves claimed state")
assertEqual(restored.mails[1].canDelete, true, "claimed mail can be deleted")
assertEqual(balance(saved, 21000002), 120, "restart cannot issue resources again")
assertEqual(balance(saved, 21100001), 10, "restart cannot issue tickets again")
package.loaded["MailWindow"] = nil
package.preload["MailWindow"] = function()
  return {InitList = function() return #MailData.mails end}
end
package.preload["MailMgr"] = function()
  return {OpenMailWindow = function() return #MailData.mails end}
end
MailData.mails = {}
package.loaded["MailData"] = nil
require("MailData")
assertEqual(require("MailWindow").InitList(), 1, "mail window reload restores the local mail once")
assertEqual(require("MailWindow").InitList(), 1, "mail window reload does not duplicate the local mail")
MailData.mails = {}
restarted.handlers.GetAllMailsReq({mailSeq = 0})
assertEqual(require("MailMgr").OpenMailWindow(), 1, "mail manager sees the local mail before opening")
mail.handlers.DeleteMailReq({mailUid = UID})
assertEqual(saved.localMail.deleted, true, "claimed deletion is saved")
assertEqual(#restarted.handlers.GetAllMailsReq({mailSeq = 0}).mails, 0, "deleted mail is absent")
restarted.initialize_profile()
assertEqual(#restarted.handlers.GetAllMailsReq({mailSeq = 0}).mails, 0, "deleted mail is not reissued")
ok = pcall(mail.handlers.FetchMailAttachmentReq, {mailUid = 999})
assertEqual(ok, false, "unknown mail is rejected")

print("OFFLINE_MAIL_LUA_OK")
