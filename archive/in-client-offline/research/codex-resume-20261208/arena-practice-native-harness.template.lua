-- Research launcher. The staging helper must replace the reviewed commit marker.
local path=CS.UnityEngine.Application.persistentDataPath
local f=assert(io.open(path..'/StarfallOffline/profile-slot.txt','r'))
assert(f:read('a')=='arena-practice-native');f:close()
local result=assert(loadfile(path..'/o.codex-approved.lua'))()
assert(result.store.load().testFixture.localSimulation)
local function eq(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not eq(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local function log(s)
 local out=assert(io.open(path..'/offline_arena_practice_report.txt','a'))
 out:write(os.time()..' '..s..'\n');out:close()
end
local function count(p,id)
 local n=0;for _,row in ipairs(p.items)do if row.itemId==id then n=n+row.count end end;return n
end
local function poll()
 local name=path..'/offline_arena_practice_command.lua'
 local command=io.open(name,'r')
 if command then
  local source=command:read('a');command:close();os.remove(name)
  local ok,failure=xpcall(function()assert(load(source))()(result,{log=log,eq=eq,count=count})end,debug.traceback)
  if not ok then log('COMMAND_ERROR '..failure)end
 end
 LeanTween.delayedCall(.3,poll)
end
LeanTween.delayedCall(20,function()
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 log('status=READY commit=@REVIEWED_COMMIT@ noForcedStartupWindow=true session='..result.transactionSession)
 poll()
end)
return result
