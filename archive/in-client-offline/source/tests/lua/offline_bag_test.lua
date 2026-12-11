local root, game, case = arg[1], arg[2], arg[3]
package.path = game .. "/?.lua;" .. root .. "/patches/lua/?.lua;" .. package.path
Json = require("Json")
TableData = require("TableData")
Proto = require("Proto")
COMMON_ITEM_ID = {ENERGY = 21000004}
local files = {}
Application = {persistentDataPath = "/memory"}
CS = {System = {IO = {Directory = {CreateDirectory = function() end}, File = {
 Exists = function(p) return files[p] ~= nil end,
 ReadAllText = function(p) return assert(files[p]) end,
 WriteAllText = function(p,s) files[p] = s end,
 Copy = function(a,b) files[b] = assert(files[a]) end,
 Delete = function(p) files[p] = nil end,
}}}}
local P = require("OfflineProfile")
local uin, uid, now = 9007199254741011, 9007199254741090, 1796703000
local store = P.new_store(case)
local function item(n,id,count,expiry,owner)
 return {itemUid=uid+n,itemId=id,count=count,expireStamp=expiry or 0,uin=owner or uin}
end
store.save({actor={uin=uin,level=22},items={},nextItemUid=uid+100})
local energy = require("OfflineEnergy").new(store,1,function() return now end)
local Bag = require("OfflineBag")
local bag = Bag.new(store,1,energy,function() return now end)
local function eq(a,b,label) assert(a==b,(label or "value")..": "..tostring(a).." ~= "..tostring(b)) end
local function deep(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not deep(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function seed(items,fn)
 local p=store.load();p.items=items;if fn then fn(p) end;store.save(p)
end
local function call(name,msg,seq) return bag.handlers[name](msg,{sequence=seq}) end
local function use(n,count,param,seq) return call("UseItemReq",{itemUid=uid+n,count=count,params=param},seq) end
local function stack(n)
 for _,v in ipairs(store.load().items) do if v.itemUid==uid+n then return v end end
end
local function count(id)
 local n=0;for _,v in ipairs(store.load().items) do if v.itemId==id and v.uin==uin then n=n+v.count end end;return n
end
local function reject(name,msg,seq,reason)
 local before,rev=store.load(),store.revision()
 local ok,r=pcall(call,name,msg,seq)
 if reason then
  assert(ok and r._offlineDisabledReason and r._offlineDisabledReason:find(reason,1,true),"missing precise disabled reason")
 else assert(not ok,"invalid request succeeded") end
 assert(deep(before,store.load()),"rejection mutated profile")
 eq(store.revision(),rev,"rejection revision")
 return r
end
local function drop(result,id,n)
 local total=0
 for _,d in ipairs(result.items) do
  eq(d.item.tupleType,1,"ordinary tuple")
  if d.item.itemId==id then
   assert(math.tointeger(d.item.uid),"missing exact reward UID")
   total=total+d.item.count
  end
 end
 eq(total,n,"actual reward tuples")
end

if case=="currency" then
 seed({item(1,21000002,2),item(2,21000001,7),item(3,21000002,10)})
 local requests={}
 Net={AddListener=function() end,Send=function(n,m,cb) requests[#requests+1]={n,m};cb(call(n,m,1)) end}
 require("BagService")
 local got
 BagService.UseItemReq(tostring(uid+1),2,nil,function(r) got=r end)
 eq(requests[1][2].params,"nil","original request serializes nil")
 eq(stack(1),nil,"used stack removed")
 eq(stack(3).count,10,"other same-id UID untouched")
 eq(count(21000001),247,"currency award")
 drop(got,21000001,240)
elseif case=="choice" then
 seed({item(1,21090502,2)},function(p) p.nextItemUid=uid end)
 local r=use(1,2,"2",1)
 eq(count(21100001),2,"selected exact second choice")
 eq(count(21100004),0,"first choice absent")
 drop(r,21100001,2)
 assert(r.items[1].item.uid~=uid+1,"reward cannot reuse the consumed source UID")
 eq(stack(1),nil,"box deletion")
elseif case=="job" then
 seed({item(1,21090102,1)})
 local r=use(1,1,"3",1)
 eq(#r.items,3,"whole profession group")
 for _,id in ipairs({21173105,21173205,21173305}) do eq(count(id),1,"third group");drop(r,id,1) end
 eq(count(21172105),0,"position is not profession id")
elseif case=="batch" then
 seed({item(1,21000311,2),item(2,21000313,1),item(3,21000312,3)})
 local r=call("BatchUseItemsReq",{itemUid2Count={[tostring(uid+1)]=2,[uid+2]=1,[uid+3]=3}},1)
 drop(r,21000301,5);drop(r,21000302,1)
 eq(#store.load().items,2,"consumed UID rows removed")
 eq(count(21000301),5);eq(count(21000302),1)
 -- Exercise both unchanged client senders, including the closure supplied to the external shop.
 require("GlobalConst")
 CS.UnityEngine, CS.InputGesture = {}, {}
 local sequence, sent = 1, 0
 Net = {Send=function(name,msg,callback)
  if name=="GetShopInfoReq" then callback({});return end
  eq(name,"BatchUseItemsReq","original batch protocol")
  sequence=sequence+1;sent=sent+1
  drop(call(name,msg,sequence),21000301,2)
 end}
 local service=require("AbyssExploreService")
 seed({item(1,21000311,2)})
 service.SellItemsReq({[tostring(uid+1)]=2})
 eq(count(21000301),2,"internal original service consumes the specified UID")
 local external
 WinResConfig={AbyssShopWindow={name="shop"}}
 OpenWindow=function(name,_,fn) eq(name,"shop");external=fn end
 local manager=require("AbyssExploreMgr")
 manager.OpenShopExternal(false)
 seed({item(1,21000312,2)})
 assert(type(external)=="function","original external shop callback")
 external({[uid+1]=2})
 eq(count(21000301),2,"external original sender consumes the specified UID")
 eq(sent,2,"two original batch senders")
elseif case=="invalid" then
 seed({item(1,21090502,3),item(2,21000311,2)})
 local seq=0
 for _,m in ipairs({
  {itemUid=uid+1,count=0,params="1"},{itemUid=uid+1,count=-1,params="1"},
  {itemUid=uid+1,count=1.5,params="1"},{itemUid=uid+1,count=4,params="1"},
  {itemUid=uid+1,count=1,params="0"},{itemUid=uid+1,count=1,params="3"},
  {itemUid=uid+1,count=1,params="1.5"},{itemUid=uid+1,count=1,params=1},
  {itemUid=uid+99,count=1,params="1"},{itemUid=0,count=1,params="1"},
 }) do seq=seq+1;reject("UseItemReq",m,seq) end
 reject("BatchUseItemsReq",{itemUid2Count={[uid+2]=1,[uid+99]=1}},20)
 reject("BatchUseItemsReq",{itemUid2Count={[uid+2]=1,[uid+1]=1}},21)
 reject("BatchUseItemsReq",{itemUid2Count={}},22)
 reject("BatchUseItemsReq",{itemUid2Count={[uid+2]=0}},23)
 seed({item(1,21090502,1)},function(p) p.actor.level=0 end)
 reject("UseItemReq",{itemUid=uid+1,count=1,params="1"},24)
elseif case=="ownership" then
 seed({item(1,21000002,2,0,uin+1),item(2,21000002,1,now-1),item(3,21000002,1),
  item(4,21000001,50,0,uin+1),item(5,21000001,20,now-1)})
 reject("UseItemReq",{itemUid=tostring(uid+1),count=1,params="nil"},1)
 reject("UseItemReq",{itemUid=uid+2,count=1,params="nil"},2)
 reject("UseItemReq",{itemUid=uid+3,count=2,params="nil"},3)
 drop(use(3,1,"nil",4),21000001,120)
 eq(stack(4).count,50,"foreign reward stack untouched")
 eq(stack(5).count,20,"expired reward stack untouched")
 local valid=0
 for _,v in ipairs(store.load().items) do if v.itemId==21000001 and v.uin==uin and v.expireStamp==0 then valid=valid+v.count end end
 eq(valid,120,"new own stack with exact uid")
 -- Legacy missing/zero owner is compatible, while explicit foreign int64 remains distinct.
 seed({item(1,21000002,2)},function(p) p.items[1].uin=0 end)
 drop(use(1,1,"nil",5),21000001,120)
 seed({item(1,21110001,1),item(2,21000004,1600,0,uin+1),item(3,21000004,10),item(4,21100001,0)})
 drop(use(1,1,"nil",6),21000004,30)
 eq(stack(2).count,1600,"foreign energy is not balance or award target")
 eq(stack(3).count,40,"energy award belongs to current account")
 assert(stack(4),"unrelated zero stack retained")
elseif case=="energy" then
 seed({item(1,21110001,2),item(2,21000004,1620)})
 drop(use(1,1,"nil",1),21000004,30)
 eq(count(21000004),1650,"overflow cap exact boundary");eq(stack(1).count,1)
 reject("UseItemReq",{itemUid=uid+1,count=1,params="nil"},2)
 local rates={[21110001]=30,[21110002]=120,[21110003]=30,[21110004]=60,[21110005]=120,[21110006]=300,[21110007]=60}
 local seq=3
 for id,n in pairs(rates) do
  seed({item(1,id,1),item(2,21000004,0)})
  drop(use(1,1,"nil",seq),21000004,n);eq(count(21000004),n);seq=seq+1
 end
elseif case=="pending" then
 local cases={{21090101,"掉落池"},{21000401,"掉落池"},{21090055,"实体创建与重复转换"},{21000017,"权益"}}
 for i,v in ipairs(cases) do
  seed({item(1,v[1],100)})
  reject("UseItemReq",{itemUid=uid+1,count=1,params="nil"},i,v[2])
 end
 seed({item(1,21100001,1)})
 reject("SaleItemReq",{itemUid=uid+1,count=1},10,"出售单价")
elseif case=="recovery" then
 local rate=TableData.GetConfig(70010002,"BaseFixed").int_value
 seed({item(1,21110001,1),item(2,21000004,10)},function(p)
  p.energyState={nextRecoverStamp=now-rate,lastSettleStamp=now-rate*2}
 end)
 drop(use(1,1,"nil",1),21000004,30)
 eq(count(21000004),42,"two natural ticks and medicine in same transaction")
 local p=store.load();eq(p.energyState.nextRecoverStamp,now+rate,"original recovery clock")
 seed({item(1,21110001,1),item(2,21000004,1621)},function(p)
  p.energyState={nextRecoverStamp=now-rate,lastSettleStamp=now-rate*2}
 end)
 reject("UseItemReq",{itemUid=uid+1,count=1,params="nil"},2)
elseif case=="protocol-range" then
 seed({item(1,21000002,17895698)})
 local reason = reject("UseItemReq",{itemUid=uid+1,count=17895698,params="nil"},1)
 assert(tostring(reason):find("请分批使用",1,true),"existing bag overflow diagnostic offers the batch-size remedy")
 seed({item(1,21000311,2147483647),item(2,21000312,2147483647)})
 reject("BatchUseItemsReq",{itemUid2Count={[uid+1]=2147483647,[uid+2]=2147483647}},2)
 seed({item(1,21000311,2147483647)})
 drop(call("BatchUseItemsReq",{itemUid2Count={[uid+1]=2147483647}},3),21000301,2147483647)
elseif case=="sequence-normalization" then
 seed({item(1,21000002,5)})
 local first=use(1,1,"nil",10)
 local rev=store.revision()
 bag=Bag.new(store,1.0,energy,function() return now end)
 assert(deep(use(1,1,"nil",10.0),first),"equal numeric sequence and session replay")
 eq(store.revision(),rev,"numeric representation cannot duplicate a receipt")
 eq(stack(1).count,4,"equal numeric sequence deducts once")
 drop(use(1,1,"nil",4294967295),21000001,120)
 drop(use(1,1,"nil",2147483648),21000001,120)
 drop(use(1,1,"nil",0),21000001,120)
 reject("UseItemReq",{itemUid=uid+1,count=1,params="nil"},4294967296)
 reject("UseItemReq",{itemUid=uid+1,count=1,params="nil"},-1)
elseif case=="replay" then
 seed({item(1,21000002,2)})
 local r=use(1,2,"nil",10);local rev=store.revision()
 assert(deep(use(1,2,"nil",10),r),"receipt before exhausted material validation")
 eq(store.revision(),rev,"same session replay")
 local restarted=P.new_store(case)
 bag=Bag.new(restarted,1,require("OfflineEnergy").new(restarted,1,function() return now end),function() return now end)
 assert(deep(use(1,2,"nil",10),r),"restart receipt")
 eq(restarted.revision(),rev,"restart no write")
 local other=P.new_store("other");other.save({actor={uin=uin,level=22},items={item(1,21000002,2)}})
 local otherBag=Bag.new(other,1,require("OfflineEnergy").new(other,1),function() return now end)
 otherBag.handlers.UseItemReq({itemUid=uid+1,count=2,params="nil"},{sequence=10})
 eq(other.revision(),2,"separate slot settles independently")
end
print("OFFLINE_BAG_OK "..case)
