-- Host only. This script installs fake live-state sentinels in its own process.
local root, frozenDir, enumFile, sourceDir = ...
assert(root and frozenDir and enumFile and sourceDir, "usage: probe.lua repository compiled-bytecode enum-file frozen-source")
local game = root .. "/outputs/game-source-134405"
local allowed = {
  assert=assert, error=error, ipairs=ipairs, next=next, pairs=pairs, pcall=pcall,
  rawequal=rawequal, rawget=rawget, rawset=rawset, select=select,
  setmetatable=setmetatable, getmetatable=getmetatable, tonumber=tonumber,
  tostring=tostring, type=type, xpcall=xpcall, _VERSION=_VERSION
}
local tracked = {"BattleMgr","BattleData","BattleControl","BattleScene","BattleOperation","TableData","CardData","MessageSendToGameServer","IsBattleServer","IsBattleTest","DataFromeGameServer"}
local standard = {"math","table","string","utf8"}
local rngCalls = 0
local globalBefore, packageBefore, stdBefore = {}, {}, {}
local liveSentinels = {}
for _,k in ipairs(tracked) do
  liveSentinels[k]={frame=987, cache={value=k}}
  _G[k]=liveSentinels[k]
end
for _,k in ipairs(tracked) do globalBefore[k] = _G[k] end
for k,v in pairs(package.loaded) do packageBefore[k]=v end
for _,k in ipairs(standard) do
  stdBefore[k]={}
  for m,v in pairs(_G[k]) do stdBefore[k][m]=v end
end
local function sameKeys(before, after, name)
  for k,v in pairs(before) do assert(rawequal(v,after[k]),name .. " changed " .. tostring(k)) end
  for k,v in pairs(after) do assert(rawequal(v,before[k]),name .. " added " .. tostring(k)) end
end
local function copy(v, seen)
  if type(v) ~= "table" then
    assert(type(v) == "string" or type(v) == "number" or type(v) == "boolean" or v == nil, "invalid data boundary")
    return v
  end
  assert(getmetatable(v) == nil, "unexpected metatable")
  seen = seen or {}
  assert(not seen[v], "cycle at data boundary")
  seen[v] = true
  local out = {}
  for k,item in pairs(v) do out[copy(k, seen)] = copy(item, seen) end
  seen[v] = nil
  return out
end
local function canonical(v)
  if type(v) ~= "table" then return string.format("%q",v) end
  local keys = {}
  for k in pairs(v) do keys[#keys+1] = k end
  table.sort(keys, function(a,b) if type(a)~=type(b) then return type(a)<type(b) end return a<b end)
  local fields = {}
  for i,k in ipairs(keys) do fields[i]=canonical(k).."="..canonical(v[k]) end
  return "{"..table.concat(fields,",").."}"
end
local function makePrivateEnvironment()
  local env = { IsBattleServer=true, IsBattleTest=false, package={loaded={}}, os={clock=os.clock} }
  for k,v in pairs(allowed) do env[k]=v end
  for _,k in ipairs(standard) do
    env[k]={}
    for fn,value in pairs(_G[k]) do env[k][fn]=value end
  end
  env.math.random=function()
    rngCalls=rngCalls+1
    error("unexpected private math.random; original battle gets explicit seeds")
  end
  env.math.randomseed=env.math.random
  env._G=env
  local moduleBytes = {}
  local imported = {}
  local missing = {}
  local observers = {CS=true,Net=true,UIMgr=true,FileManager=true,UpdateManager=true,LoginData=true,Time=true,Application=true,io=true,debug=true,collectgarbage=true}
  local access={}
  setmetatable(env,{__index=function(_,k)
    if observers[k] then access[k]=(access[k] or 0)+1 end
    return nil
  end})
  local inFlight = {}
  function env.require(name)
    assert(type(name)=="string" and name:match("^[%a_][%w_]*$") and name ~= "Proto","invalid private module "..tostring(name))
    local loaded = env.package.loaded
    if loaded[name] ~= nil and loaded[name] ~= false then return loaded[name] end
    assert(not inFlight[name], "recursive require for "..name)
    inFlight[name]=true
    local path = frozenDir .. "/" .. name .. ".lua"
    local chunk, msg
    local raw = io.open(path,"rb")
    if raw then
      local data = raw:read("a")
      raw:close()
      moduleBytes[name] = #data
      chunk,msg = load(data,"@"..name..".bytes","b",env)
    else
      chunk,msg = loadfile(sourceDir .. "/" .. name .. ".lua","t",env)
    end
    if not chunk then missing[name] = msg; inFlight[name]=nil; error(msg,0) end
    imported[name]=true
    local ok, result = pcall(chunk,name)
    inFlight[name]=nil
    if not ok then error(result,0) end
    if result ~= nil then loaded[name]=result end
    if loaded[name] == nil then loaded[name]=true end
    return loaded[name]
  end
  -- The descriptor is generated only from enum rows in the frozen multiline protocol.
  env.ProtoEnum=assert(loadfile(enumFile,"t",env))()
  env.require("Util")
  env.print,env.printWarning,env.printError = function() end,function() end,function() end
  env.require("GlobalConst")
  env.TableData=env.require("TableData")
  -- Original client tables are split. Keep the original TableData cache private and
  -- perform the same local merge when the battle-server branch expects premerged data.
  env.TableData.GetConfig = function(id, name)
    local config = env.TableData.GetTable(name)
    if not config then return end
    if config[id] == nil and config.step and id >= config.minId and id <= config.maxId then
      local index = math.floor((id - config.minId) / config.step)
      local tag = name .. "Part" .. index
      if config.requiredSplitTable[index] == nil then
        env.require(tag)
        for k,v in pairs(assert(env[tag],tag)) do config[k]=v end
        env[tag],env.package.loaded[tag]=nil,nil
        config.requiredSplitTable[index]=1
      end
    end
    return config[id]
  end
  env.MathUtil=env.require("MathUtil")
  env.NumberUtil=env.require("NumberUtil")
  env.StringUtil=env.require("StringUtil")
  env.require("ActorScriptList")
  env.require("CardScriptList")
  env.require("BattleScriptList")
  return env, imported, moduleBytes, access, missing
end
local function reportSet(label,t)
  local keys={}
  for k in pairs(t) do keys[#keys+1]=k end
  table.sort(keys)
  print(label..":"..table.concat(keys,","))
end
local function run(env,init)
  env.MessageSendToGameServer = nil
  local start=os.clock()
  local inputCanonical=canonical(init)
  debug.sethook(function() if os.clock()-start>8 then error("solver wall budget at frame "..tostring(env.BattleControl.curFixedFrame)) end end,"",50000)
  local ok, err = xpcall(function() env.BattleMgr.InitBattle({initData=copy(init)},true,false) end,debug.traceback)
  debug.sethook()
  if not ok then error(err,0) end
  local result = copy(assert(env.MessageSendToGameServer))
  env.MessageSendToGameServer = nil
  local data = result.battleData
  assert(canonical(init) == inputCanonical, "input changed across boundary")
  env.BattleScene.Clear()
  local dl,dr=0,0
  for _,v in ipairs(data.unitDamage) do
    if v.camp==env.BATTLE_CAMP_FLAG.LEFT then dl=dl+(v.damage or 0) else dr=dr+(v.damage or 0) end
  end
  print(("fight=%d win=%s frames=%d damage=%d,%d teams=%d,%d records=%d skills=%d seconds=%.3f"):format(init.seqId,tostring(result.win),data.totalFrame,dl,dr,#data.teamState1.cardStates,#data.teamState2.cardStates,#data.unitRecords,#data.skillInfos,os.clock()-start))
  return result
end
local env, imported, moduleBytes, access, missing=makePrivateEnvironment()
local env2=makePrivateEnvironment()
for _,k in ipairs({"BattleMgr","BattleData","BattleScene","BattleControl","BattleOperation","TableData","CardData","table","math","string","package"}) do
  assert(type(env[k])=="table" and not rawequal(env[k],env2[k]),"shared private singleton "..k)
  assert(not rawequal(env[k],_G[k]),"private alias to host "..k)
end
local cfg=env.TableData.GetConfig(50300101,"BaseArenaLevel")
local publicFixture=assert(loadfile(root.."/patches/lua/OfflineBattleFixture.lua","t",{}))()
local seeds=publicFixture.initData.randomSeeds
local function team(uin,left,level)
  local units={}
  for i,id in ipairs(cfg.card_list) do
    local pos=cfg.card_site[i]
    if left then pos=(18-math.floor(pos/100))*100+pos%100 end
    local fashion=env.TableData.GetConfig(id,"BaseCard").fashion_id
    units[i]={uid=9000000000000+uin*100+i,uin=uin,id=id,pos=pos,level=level,quality=0,grade=0,fashionId=fashion,skillLevels={},badgeSuitIds={},badgeAttributes={}}
  end
  return {uin=uin,unitList=units,burstId=1001,leaderCardId=cfg.card_list[1],burstOrderSetting={},allSealIds={},sealBigAttrs={},attrItemIds={}}
end
local function init(seq,left,right)
  return {seqId=seq,sceneType=5,stageId=2,randomSeeds=seeds,actorLeft=team(11,true,left),actorRight=team(22,false,right),neutral={uin=0,unitList={}},enemyUin=22,mapId=50301101,limitFrame=5400,simulate=true}
end
local function runSliced(env, initData)
  local preBattle, step = env.BattleScene.DealPreBattle, env.BattleControl.UpdateProcess
  local originalStart=env.BattleControl.Start
  local sourceDigest=canonical(initData)
  local finished
  local steps, yields, largest=0,0,0
  local worker=coroutine.create(function()
    env.BattleControl.Start=function(delayClearScene)
      assert(delayClearScene==true)
      preBattle()
      while not env.BattleControl.isOver do
        local sliceStart=os.clock()
        local sliceSteps=0
        repeat
          step()
          steps=steps+1
          sliceSteps=sliceSteps+1
          assert(steps <= 9000 and env.BattleControl.curFixedFrame <= 5400,"private work budget exceeded")
        until env.BattleControl.isOver or sliceSteps >= 32 or os.clock()-sliceStart >= 0.01
        largest=math.max(largest,os.clock()-sliceStart)
        if not env.BattleControl.isOver then
          coroutine.yield()
        end
      end
    end
    env.MessageSendToGameServer=nil
    env.BattleMgr.InitBattle({initData=copy(initData)},true,false)
    finished=copy(assert(env.MessageSendToGameServer))
    env.MessageSendToGameServer=nil
    env.BattleScene.Clear()
  end)
  local started=os.clock()
  debug.sethook(worker,function()
    if os.clock()-started > 8 then error("private worker timeout") end
  end,"",50000)
  while coroutine.status(worker) ~= "dead" do
    local ok, err=coroutine.resume(worker)
    if not ok then
      env.BattleControl.Start=originalStart
      error(debug.traceback(worker,err),0)
    end
    yields=yields+1
    assert(_G.BattleControl.frame==987 and _G.BattleData.cache.value=="BattleData","sentinel changed across yield")
  end
  debug.sethook(worker)
  env.BattleControl.Start=originalStart
  assert(canonical(initData)==sourceDigest,"sliced input changed")
  print(("sliced steps=%d resumes=%d largest_slice=%.4fs"):format(steps,yields,largest))
  return finished
end
math.randomseed(87654,12345)
local expectedFirst, expectedSecond=math.random(),math.random()
math.randomseed(87654,12345)
assert(math.random()==expectedFirst)
local first=run(env,init(1,40,1))
local defeat=run(env,init(2,1,40))
local repeated=run(env,init(1,40,1))
local independent=run(env2,init(1,40,1))
local sliced=runSliced(env,init(1,40,1))
local slicedDefeat=runSliced(env,init(2,1,40))
assert(canonical(first)==canonical(repeated),"result changed reusing private env")
assert(canonical(first)==canonical(independent),"result changed in second private env")
assert(canonical(first)==canonical(sliced) and canonical(defeat)==canonical(slicedDefeat),"sliced original result differs")
assert(first.win and first.battleData.totalFrame==1271 and not defeat.win and defeat.battleData.totalFrame==1270,"previous probe parity")
assert(math.random()==expectedSecond,"host random stream changed")
assert(rngCalls==0,"host RNG is not used")
for _,k in ipairs(tracked) do
  assert(rawequal(_G[k],globalBefore[k]) and _G[k].frame==987 and _G[k].cache.value==k,"host global changed "..k)
end
sameKeys(packageBefore,package.loaded,"host package.loaded")
for _,k in ipairs(standard) do sameKeys(stdBefore[k],_G[k],"host "..k) end
reportSet("required",imported)
reportSet("reencoded_hooks",moduleBytes)
reportSet("checked_optional_globals",access)
reportSet("missing",missing)
print("ARENA_ISOLATION_OK result_repeat_intra_and_inter_env=stable sliced_result_equal=true main_rng_unchanged=true")
