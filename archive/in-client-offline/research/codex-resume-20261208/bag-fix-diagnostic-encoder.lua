return function(result,util)
 local fn=Net.Send
 assert(debug.getinfo(fn).source:find("/files/o",1,true),"unexpected Net.Send")
 for i=1,40 do
  local name=debug.getupvalue(fn,i)
  if not name then break end
  if name=="Json" then
   debug.setupvalue(fn,i,{decode=require("OfflineJson").decode,encode=assert(_G.Json.encode)})
   util.log("diagnosticEncoderCorrected=true previousClicksStoppedBeforeSend=true revision="..result.store.revision())
   return
  end
 end
 error("diagnostic encoder upvalue missing")
end
