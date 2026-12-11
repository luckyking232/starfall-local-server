local path=CS.UnityEngine.Application.persistentDataPath
local f=assert(io.open(path.."/StarfallOffline/profile-slot.txt","r"))
assert(f:read("a")=="actor-research","wrong research slot");f:close()
local result=assert(loadfile(path.."/o.actor-base.lua"))()
assert(result.store.load().testFixture.localSimulation,"missing fixture")
local function log(s)
 local f=assert(io.open(path.."/offline_actor_ui_probe.txt","a"));f:write(tostring(os.time()).." "..s.."\n");f:close()
end
local function inspectRename(attempt)
 local rename=package.loaded["RenameWindow"]
 if type(rename)=="table" and type(rename.UpdateInfo)=="function" then
  for i=1,15 do
   local name,value=debug.getupvalue(rename.UpdateInfo,i)
   if name=="uis" and value and value.Main and value.Main.Rename1 then
    local input=value.Main.Rename1.NameTxt
    log("originalRenameMaxLength="..tostring(input.maxLength))
    return
   end
  end
 end
 if attempt<180 then LeanTween.delayedCall(1,function() inspectRename(attempt+1) end) end
end
LeanTween.delayedCall(15,function()
 local ok,err=xpcall(function()
  ActorService.GetSelfDetailInfoReq()
  inspectRename(1)
  log("originalPlayerWindowRequested")
 end,debug.traceback)
 if not ok then log("ERROR "..tostring(err));error(err) end
end)
return result
