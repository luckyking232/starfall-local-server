return function(result,util)
 local path=CS.UnityEngine.Application.persistentDataPath.."/StarfallOffline/seals-ui-research/profile.json"
 local f=assert(io.open(path,"r"));local bytes=f:read("a");f:close()
 _G.codexSealUIRejectionGuard={profile=result.store.load(),revision=result.store.revision(),bytes=bytes,path=path}
 util.log("armedZeroWriteGuard revision=".._G.codexSealUIRejectionGuard.revision)
end
