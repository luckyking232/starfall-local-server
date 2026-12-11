local root = arg[1]
local source = arg[2]
local required = {}
local loaded = nil

Application = {persistentDataPath = "/mem"}
local originalDofile = dofile
require = function(name)
  table.insert(required, name)
  return name
end
dofile = function(path)
  assert(path == "/mem/o", "unexpected external script path")
  loaded = path
  require("LoginMgr")
  require("LoginData")
  require("LoginService")
  return "offline-loaded"
end

originalDofile(source)
assert(loaded == "/mem/o", "external script did not execute")
assert(table.concat(required, ",") == "LoginMgr,LoginData,LoginService", "original login modules changed")
print("LOGIN_STUB_LUA_OK")
