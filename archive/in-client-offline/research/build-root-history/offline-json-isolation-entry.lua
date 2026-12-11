local path = CS.UnityEngine.Application.persistentDataPath
local function log(value)
  local file = io.open(path .. "/offline_json_isolation.txt", "a")
  if file then
    file:write(tostring(value) .. "\n")
    file:close()
  end
end
CS.xasset.Assets.Updatable = false
CS.SDKManager.Instance.UseSDK = false
require("LoginMgr")
require("LoginData")
require("LoginService")
local function timed(label, callback)
  log("begin " .. label .. " clock=" .. tostring(os.clock()))
  local instructions = 0
  local lastLine = -1
  debug.sethook(function()
    instructions = instructions + 100
    if instructions >= 2000000 then
      debug.sethook()
      error("diagnostic instruction budget: " .. label)
    end
    local info = debug.getinfo(2, "Sl")
    if info and info.currentline ~= lastLine and info.short_src:match("Json") then
      lastLine = info.currentline
      log("at " .. tostring(info.short_src) .. ":" .. tostring(info.currentline) .. " " .. tostring(info.name) .. " count=" .. tostring(instructions))
    end
  end, "", 100)
  local ok, value, nextPos = xpcall(callback, debug.traceback)
  debug.sethook()
  log("end " .. label .. " ok=" .. tostring(ok) .. " value=" .. tostring(value) .. " next=" .. tostring(nextPos) .. " count=" .. tostring(instructions) .. " clock=" .. tostring(os.clock()))
end
log("version=" .. tostring(_VERSION))
log("find=" .. tostring(string.find('{"a":1}', '"', 2, true)))
timed("small-number", function() return Json.decode('{"a":1}') end)
timed("small-string", function() return Json.decode('{"a":"foo"}') end)
timed("unicode-string", function() return Json.decode('{"a":"\230\156\172\229\156\176"}') end)
timed("archive", function()
  local text = CS.System.IO.File.ReadAllText(path .. "/StarfallOffline/archive/profile.json")
  log("archive-bytes=" .. tostring(#text))
  return Json.decode(text)
end)
log("probe-end")
