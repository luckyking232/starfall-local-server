return function(runtime, input)
  local game = {IsBattleServer = true, IsBattleTest = false, os = {clock = os.clock}, package = {loaded = {}}}
  for key in ("assert error ipairs next pairs pcall rawequal rawget rawset select setmetatable getmetatable tonumber tostring type xpcall _VERSION"):gmatch("%S+") do
    game[key] = _G[key]
  end
  for _, key in ipairs({"math", "table", "string", "utf8"}) do
    game[key] = {}
    for name, value in pairs(_G[key]) do game[key][name] = value end
  end
  game.math.random = function() error("original world boss used host random") end
  game.math.randomseed = game.math.random
  game._G = game
  local loading = {}
  function game.require(name)
    local modules = game.package.loaded
    if modules[name] then return modules[name] end
    assert(name:match("^[%a_][%w_]*$") and not loading[name], name)
    local file = assert(io.open(runtime .. "/" .. name .. ".lua", "rb"))
    local bytes = file:read("a")
    file:close()
    assert(bytes:sub(1, 5) == "\27Lua\84", name)
    local chunk = assert(load(bytes, "@" .. name .. ".bytes", "b", game))
    loading[name] = true
    local result = chunk(name)
    loading[name] = nil
    modules[name] = result or modules[name] or true
    return modules[name]
  end
  game.require("Util")
  game.Proto = game.require("Proto")
  game.require("GlobalConst")
  game.TableData = game.require("TableData")
  local get = game.TableData.GetConfig
  function game.TableData.GetConfig(id, name, noPrint)
    local row = get(id, name, noPrint)
    if row then return row end
    -- The original server config lookup expects merged tables, while assets are split.
    local config = game.TableData.GetTable(name)
    if config and config.step and type(id) == "number" and id >= config.minId and id <= config.maxId then
      local index = (id - config.minId) // config.step
      local part = name .. "Part" .. index
      if not config.requiredSplitTable[index] then
        game.require(part)
        for key, value in pairs(assert(game[part], part)) do config[key] = value end
        config.requiredSplitTable[index] = true
      end
      return config[id]
    end
  end
  game.MathUtil, game.NumberUtil, game.StringUtil = game.require("MathUtil"), game.require("NumberUtil"), game.require("StringUtil")
  game.require("ActorScriptList")
  game.require("CardScriptList")
  game.require("BattleScriptList")
  local started = os.clock()
  debug.sethook(function()
    assert(os.clock() - started < 25, "original world boss did not complete")
  end, "", 50000)
  local ok, failure = xpcall(function()
    game.BattleMgr.InitBattle({initData = input}, true, false)
  end, debug.traceback)
  debug.sethook()
  assert(ok, failure)
  local result = assert(game.MessageSendToGameServer, "original world boss produced no report")
  assert(result.battleData.totalDamage == game.BattleData.leftTotalDamage, "wrong original damage source")
  return result
end
