return function(result,util)
 local function read(fn,key)
  for i=1,60 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n==key then return v end end
  error("missing upvalue "..key)
 end
 local list=read(assert(package.loaded.BagWindow).UpdateItemList,"itemInfoList")
 util.log("bagVisibleList total="..#list.." opal="..ActorData.GetItemCount(21000001).." premium="..ActorData.GetItemCount(21000002))
 for i=1,math.min(#list,35) do
  local r=list[i];local c=TableData.GetConfig(r.itemId,"BaseItem")
  if c then util.log(i.." id="..r.itemId.." uid="..r.itemUid.." count="..r.count.." name="..c.name().." type="..c.type) end
 end
 for _,id in ipairs({21000002,21090502,21090102,21000201}) do
  local c=TableData.GetConfig(id,"BaseItem");util.log("config "..id.." effect="..tostring(c.effect_value).." useType="..tostring(c.useType).." viewType="..tostring(c.view_type))
 end
end
