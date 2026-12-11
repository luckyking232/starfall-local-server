-- Read-only geometry and state. All actions are performed separately by real input.
return function(result,u)
 local function find(fn,key,depth,seen)
  seen=seen or {};if type(fn)~='function'or seen[fn]or depth<=0 then return end;seen[fn]=true
  local info=debug.getinfo(fn)
  for i=1,info.nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end
  for i=1,info.nups do
   local _,v=debug.getupvalue(fn,i)
   if type(v)=='function'then local found=find(v,key,depth-1,seen);if found~=nil then return found end end
  end
 end
 local function uiFor(w)
  for _,name in ipairs({'InitBtn','Init','UpdateInfo','OnInit','ClickBattle','RefreshRecordItem'})do
   local value=find(w[name],'uis',7);if value then return value end
  end
 end
 local function rect(name,b)
  local ok,failure=pcall(function()
   local a=b:LocalToGlobal(Vector2.zero);local z=b:LocalToGlobal(Vector2(b.width,b.height))
   u.log('ARENA_NATIVE_CONTROL name='..name..' x='..a.x..' y='..a.y..' x2='..z.x..' y2='..z.y..
    ' visible='..tostring(b.visible)..' touchable='..tostring(b.touchable))
  end)
  if not ok then u.log('ARENA_NATIVE_GEOMETRY_UNAVAILABLE name='..name..' error='..tostring(failure))end
 end
 local function walk(value,path,depth)
  if depth<=0 then return end
  for key,item in pairs(value)do
   local name=path..'.'..tostring(key)
   if type(item)=='table'then walk(item,name,depth-1)
   elseif type(key)=='string'and(key:match('Btn$')or key:match('List$'))then
    rect(name,item)
   elseif type(key)=='string'and key:match('Txt$')then
    local ok,text=pcall(function()return item.text end)
    if ok and type(text)=='string'and#text<=240 then u.log('ARENA_NATIVE_TEXT name='..name..' text='..text)end
   end
  end
 end
 local p=result.store.load();local a=p.localArena
 u.log('ARENA_NATIVE_STATE top='..tostring(UIMgr:GetTopWindow())..' revision='..result.store.revision()..
  ' session='..result.transactionSession..' screen='..CS.UnityEngine.Screen.width..'x'..CS.UnityEngine.Screen.height..
  ' records='..tostring(a and a.recordOrder and#a.recordOrder or 0)..' pending='..tostring(a and a.pending~=nil))
 for _,name in ipairs({'HomeWindow','AdventureWindow','ArenaWindow','FormationWindow','ArenaRankWindow',
  'ArenaRecordWindow','ArenaRewardWindow','PlayerWindow','FormationCardTipsWindow','BattleUIWindow',
  'BattleFinishWindow','BattleDataWindow','BattleAxisWindow'})do
  local w=package.loaded[name];local conf=WinResConfig[name]
  if w and conf and UIMgr:IsWindowOpen(conf.name)then
   local ui=uiFor(w)
   if ui then walk(ui,name,4)else u.log('ARENA_NATIVE_UI_NOT_READY name='..name)end
   if name=='AdventureWindow'then
    local maps=find(w.RefreshArenaInfo,'chapterTypeMap',7)
    if maps then
     for index,map in pairs(maps)do
      local ok,button=pcall(function()return map:GetChild('ArenaStartBtn')end)
      if ok and button then rect('AdventureWindow.ArenaStartBtn'..tostring(index),button)end
     end
    end
   elseif name=='ArenaWindow'and ui and ui.Main and ui.Main.BattleInfo then
    for i=1,3 do rect('ArenaWindow.Enemy'..i,ui.Main.BattleInfo.root:GetChild('Enemy'..i))end
   elseif name=='ArenaRecordWindow'and ui then
    local list=ui.Main.RecordTipsList
    for i=0,list.numChildren-1 do
     local row=list:GetChildAt(i):GetChild('RecordTips')
     for _,key in ipairs({'DataBtn','PlayBackBtn','TimeAxisBtn'})do rect('ArenaRecord.row'..i..'.'..key,row:GetChild(key))end
    end
   elseif name=='FormationWindow'and ui then
    u.log('ARENA_NATIVE_FORMATION ownCount='..w.GetEmbattledCardCount()..' maxCount='..w.GetEmbattledCardMaxCount())
    local map=find(w.GetAllEnableGrid,'bottomGridMap',7)or find(w.GetGridInfo,'bottomGridMap',7)
    if map then
     for _,index in ipairs({102,104,204,303,505,603,604,606,703,1203,1305,1604,1702})do
      local grid=map[index]
      if grid and grid.gridObject then rect('Formation.grid'..index,grid.gridObject)end
     end
    end
   end
  end
 end
end
