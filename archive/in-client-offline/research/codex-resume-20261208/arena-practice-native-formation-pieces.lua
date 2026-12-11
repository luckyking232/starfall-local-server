return function(result,u)
 assert(UIMgr:IsWindowOpen(WinResConfig.FormationWindow.name))
 local w=assert(package.loaded.FormationWindow)
 local function find(fn,key,depth,seen)
  seen=seen or {};if type(fn)~='function'or seen[fn]or depth<=0 then return end;seen[fn]=true
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end
  for i=1,debug.getinfo(fn).nups do local _,v=debug.getupvalue(fn,i);if type(v)=='function'then local r=find(v,key,depth-1,seen);if r~=nil then return r end end end
 end
 local ui=assert(find(w.InitBtn,'uis',7));local data=assert(find(w.UpdateCardList,'listData',7))
 local function rect(name,b)
  local a=b:LocalToGlobal(Vector2.zero);local z=b:LocalToGlobal(Vector2(b.width,b.height))
  u.log('ARENA_PIECE_RECT name='..name..' x='..a.x..' y='..a.y..' x2='..z.x..' y2='..z.y)
 end
 local list=ui.Main.Choice.CardList
 for i=0,math.min(list.numChildren-1,7)do
  local row=list:GetChildAt(i)
  local ok,index=pcall(function()return list:ChildIndexToItemIndex(i)end)
  index=ok and index or i
  local c=data[index+1]
  if c then
   rect('ownCardIndex'..index,row)
   local config=TableData.GetConfig(c.cardId,'BaseCard')
   local states={}
   for _,pos in ipairs({102,104,204,303,505,603,604,606})do
    local good,state=pcall(w.GetPlaceGridState,pos,c)
    states[#states+1]=pos..':'..(good and tostring(state)or'error')
   end
   u.log('ARENA_OWN_CARD index='..index..' id='..c.cardId..' uid='..tostring(c.cardUid)..
    ' level='..tostring(c.level)..' job='..tostring(config and config.job)..' gridStates='..table.concat(states,','))
  end
 end
 local map=assert(find(w.ClearByUid,'cardOrBuildingInfo',7))
 for uid,row in pairs(map)do
  if row.coverObject then rect('fieldUid'..tostring(uid),row.coverObject)end
  local c=row.cardInfo or {}
  u.log('ARENA_FIELD_CARD uid='..tostring(uid)..' cardId='..tostring(c.cardId or c.id)..' level='..tostring(c.level)..' camp='..tostring(row.camp))
 end
 local positions=assert(find(w.GetEmbattledCardCount,'curCard2Pos',7));local values={}
 for uid,pos in pairs(positions)do values[#values+1]=tostring(uid)..':'..pos end;table.sort(values)
 u.log('ARENA_OWN_PLACEMENTS count='..w.GetEmbattledCardCount()..' values='..table.concat(values,','))
end
