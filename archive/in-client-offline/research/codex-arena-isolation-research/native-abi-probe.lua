-- Read-only, call from an already-running client's authorized diagnostics path.
-- Returns a table. Deployment and logging are owned by the caller.
local function readBytes(path)
  local f, message=io.open(path,"rb")
  if not f then return nil,message end
  local bytes=f:read("a")
  f:close()
  return bytes
end

return function(rawDirectory)
  local before={mgr=rawget(_G,"BattleMgr"), level=rawget(_G,"BaseArenaLevel")}
  local loadedBefore={mgr=package.loaded.BattleMgr, level=package.loaded.BaseArenaLevel}
  local env={IsBattleServer=true,print=function() end,printWarning=function() end}
  env._G=env
  local text=assert(load("return _G", "@arena-probe/env", "t", env))
  assert(rawequal(text(),env),"text _ENV did not bind")
  local summary={test="arena-private-abi", textEnv=true, modules={}}
  for _,name in ipairs({"BaseArenaLevel","BattleMgr"}) do
    local bytes,readError=readBytes(rawDirectory.."/"..name..".lua")
    if not bytes then
      summary.modules[name]={status="read-error",detail=tostring(readError)}
      break
    end
    local chunk,loadError=load(bytes,"@arena-probe/"..name,"b",env)
    if not chunk then
      summary.modules[name]={status="load-error",size=#bytes,detail=tostring(loadError)}
      break
    end
    local ok,runError=pcall(chunk)
    if not ok then
      summary.modules[name]={status="runtime-error",size=#bytes,detail=tostring(runError)}
      break
    end
    local value=env[name]
    local valid=false
    if name=="BaseArenaLevel" then
      local row=type(value)=="table" and value[50300101]
      valid=row and row.arena_map_id==50301101 and row.card_list[1]==10000101 and row.card_site[4]==1702 or false
    else
      valid=type(value)=="table" and value.isBattleServer==true and type(value.InitBattle)=="function"
    end
    summary.modules[name]={status=valid and "ok" or "semantic-mismatch",size=#bytes}
    if not valid then break end
  end
  summary.liveGlobalsUnchanged=rawequal(before.mgr,rawget(_G,"BattleMgr"))
    and rawequal(before.level,rawget(_G,"BaseArenaLevel"))
    and rawequal(loadedBefore.mgr,package.loaded.BattleMgr)
    and rawequal(loadedBefore.level,package.loaded.BaseArenaLevel)
  return summary
end
