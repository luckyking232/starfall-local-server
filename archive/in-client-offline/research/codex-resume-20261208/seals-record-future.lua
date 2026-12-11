return function(result,util)
local path=CS.UnityEngine.Application.persistentDataPath.."/offline_seals_ui_requests.json"
local records={
 {name="WearSealReq",sequence=55,msg={job=1,sealIds={21171101}}},
 {name="WearSealReq",sequence=76,msg={job=1,sealIds={21171101,21171301}}},
 {name="WearSealReq",sequence=85,msg={job=1,sealIds={21171301,21171104}}},
 {name="TakeoffSealReq",sequence=112,msg={job=1,sealId=21171104}},
 {name="WearSealReq",sequence=119,msg={job=1,sealIds={21171301,21171101}}},
 {name="CompositeSealReq",sequence=157,msg={sealId=21171101,count=2,useLucky=false}},
 {name="CompositeSealReq",sequence=179,msg={sealId=21171104,count=2,useLucky=true}},
}
local function save() local f=assert(io.open(path,"w"));f:write(Json.encode({session=result.transactionSession,records=records}));f:close() end
save()
local before=Net.Send
local handlers=require("OfflineSeals").new(result.store,result.transactionSession).handlers
Net.Send=function(name,msg,cb,ec,sequence,resend)
 local seq=sequence or Net.msgSequence
 local r=before(name,msg,cb,ec,sequence,resend)
 if handlers[name] and name~="GetSealWearInfoReq" and (result.store.load().processed_transactions or {})["seal:"..name..":"..result.transactionSession..":"..seq] then
  local found=false;for _,v in ipairs(records) do if v.name==name and v.sequence==seq then found=true end end
  if not found then records[#records+1]={name=name,sequence=seq,msg=SimpleCopy(msg)};save() end
 end
 return r
end
local p=result.store.load()
util.log("captureStarted=true priorUiReceipts="..#records.." seal4="..util.count(p,21171104).." seal5="..util.count(p,21171105).." lucky="..util.count(p,21000023))
end
