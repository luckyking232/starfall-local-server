return function(result,util)
 local count=0
 while debug.getinfo(Net.Send).source~="OfflineBootstrap" do
  local prior
  for i=1,10 do local n,v=debug.getupvalue(Net.Send,i);if n=="send" then prior=v end end
  assert(type(prior)=="function" and count<5,"unexpected Net.Send diagnostic layer")
  Net.Send=prior;count=count+1
 end
 util.log("unconsumedTimingLayersRemoved="..count.." bareProductionNetRestored=true noTimingOrGrowthClaimed=true")
end
