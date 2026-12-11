return function(result,util)
local current=Net.Send
local layers=0
while not debug.getinfo(current,"S").source:find("OfflineBootstrap",1,true) and layers<4 do
 local found
 for i=1,40 do
  local n,v=debug.getupvalue(current,i);if not n then break end
  if (n=="before" or n=="send") and type(v)=="function" then found=v;break end
 end
 assert(found,"cannot find original Net.Send without guessing")
 current=found;layers=layers+1
end
assert(debug.getinfo(current,"S").source:find("OfflineBootstrap",1,true),"unexpected network source")
Net.Send=current
util.log("bareProductionNetRestored=true removedProbeLayers="..layers.." nextSequence="..Net.msgSequence)
end
