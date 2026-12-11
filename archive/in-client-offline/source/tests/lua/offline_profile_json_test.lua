local root = arg[1]
package.path = root .. "/patches/lua/?.lua;" .. package.path
Json = dofile(root .. "/outputs/game-source-134405/Json.lua")

local files = {}
CS = {System = {IO = {
  Directory = {CreateDirectory = function(_path) end},
  File = {
    Exists = function(path) return files[path] ~= nil end,
    ReadAllText = function(path)
      if files[path] == nil then error("missing file") end
      return files[path]
    end,
    WriteAllText = function(path, text) files[path] = text end,
    Copy = function(source, target, overwrite)
      if files[target] ~= nil and not overwrite then error("target exists") end
      files[target] = files[source]
    end,
    Delete = function(path) files[path] = nil end,
  },
}}}
Application = {persistentDataPath = "/mem"}

local cardUid = 800000000000000009
local profile = {
  actor = {uin = 54321001, name = "archive"},
  cardList = {{
    cardUid = cardUid,
    uin = 54321001,
    cardId = 10000119,
    gradeUpSkills = {[41012119] = 2, [41013119] = 2},
    ownFashionIds = {[12001191] = 1772361631},
    attributes = {[40000102] = 2715},
  }},
  sceneInfos = {{sceneType = 1, currentChapter = 50000103, curChapterInfo = {chapterId = 50000103}}},
  prepare = {[10000] = {cardUid2Pos = {[cardUid] = 101}}},
  processed_battles = {["42"] = {settled_at = 1}},
  ["@n:123"] = "literal-key",
}

debug.sethook(function() error("sparse numeric keys expanded into an array") end, "", 100000)
local store = require("OfflineProfile").new_store("json-roundtrip")
local saved, saveError = pcall(store.save, profile)
debug.sethook()
assert(saved, saveError)
local encoded = files["/mem/StarfallOffline/json-roundtrip/profile.json"]
assert(#encoded < 10000, "sparse maps must not produce giant arrays")

local restarted = require("OfflineProfile").new_store("json-roundtrip")
local loaded = restarted.load()
assert(loaded.cardList[1].cardUid == cardUid, "64-bit card UID changed")
assert(loaded.cardList[1].gradeUpSkills[41012119] == 2, "skill map key lost")
assert(loaded.cardList[1].ownFashionIds[12001191] == 1772361631, "fashion map key lost")
assert(loaded.cardList[1].attributes[40000102] == 2715, "attribute map key lost")
assert(loaded.prepare[10000].cardUid2Pos[cardUid] == 101, "formation map key lost")
assert(loaded.processed_battles["42"] ~= nil, "string battle key changed to number")
assert(loaded.processed_battles[42] == nil, "string battle key must retain its type")
assert(loaded["@n:123"] == "literal-key", "reserved-looking string key changed")

local imported = require("OfflineProfile").new_store("json-import")
local ok, err = imported.import_text(restarted.export_text())
assert(ok, err)
assert(imported.load().cardList[1].ownFashionIds[12001191] == 1772361631, "export lost map key type")
assert(imported.load().cardList[1].cardUid == cardUid, "export lost 64-bit UID")

local archiveFile = assert(io.open(root .. "/build/profile.synthetic.json", "rb"))
local archiveText = archiveFile:read("a")
archiveFile:close()
files["/mem/StarfallOffline/archive/profile.json"] = archiveText
local instructions = 0
debug.sethook(function()
  instructions = instructions + 1000
  if instructions > 25000000 then
    debug.sethook()
    error("synthetic archive JSON decoder exceeded its instruction budget")
  end
end, "", 1000)
local archiveStore = require("OfflineProfile").new_store("archive")
local archiveOk, archiveProfile = pcall(archiveStore.load)
debug.sethook()
assert(archiveOk and archiveProfile, archiveProfile or "synthetic archive decoding failed")
assert(archiveProfile.localMail.localSimulation == true, "local mail state was not restored")
assert(archiveProfile.localMail.mailUid == 9007199254740993, "64-bit mail UID changed")
assert(type(archiveProfile.cardList[1].cardUid) == "number", "card UID type changed")
assert(archiveProfile.prepare[10000].cardUid2Pos[cardUid] == 101,
  "numeric formation key was not restored")
local escaped = require("OfflineJson").decode(
  [=[{"text":"\u5355\u673a \ud83d\ude00 \" \\ \n","array":[],"number":-1.5e2}]=])
assert(escaped.text == "单机 😀 \" \\ \n", "JSON escapes were not restored")
assert(type(escaped.array) == "table" and next(escaped.array) == nil, "empty array was not restored")
assert(escaped.number == -150, "JSON exponent was not restored")
assert(pcall(require("OfflineJson").decode, '{"broken":}') == false, "invalid JSON must be rejected")
print("SYNTHETIC_ARCHIVE_PROFILE_JSON_OK", instructions)
print("OFFLINE_PROFILE_JSON_OK")
