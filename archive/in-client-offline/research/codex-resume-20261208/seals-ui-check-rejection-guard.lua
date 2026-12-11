return function(result,util)
 local guard=assert(_G.codexSealUIRejectionGuard)
 local f=assert(io.open(guard.path,"r"));local bytes=f:read("a");f:close()
 assert(bytes==guard.bytes and result.store.revision()==guard.revision and util.eq(guard.profile,result.store.load()),"rejected first-growth branch wrote profile")
 util.log("firstGrowthRejected profileBytesUnchanged=true profileUnchanged=true revision="..guard.revision)
 _G.codexSealUIRejectionGuard=nil
end
