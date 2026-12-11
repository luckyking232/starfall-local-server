return function(result,u)
 local function find(fn,key,depth,seen)
  seen=seen or {};if seen[fn] or depth<=0 then return end;seen[fn]=true
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if n==key then return v end end
  for i=1,debug.getinfo(fn).nups do local n,v=debug.getupvalue(fn,i);if type(v)=='function' then local x=find(v,key,depth-1,seen);if x then return x end end end
 end
 local function rect(name,b)
  local p=b:LocalToGlobal(Vector2.zero);local q=b:LocalToGlobal(Vector2(b.width,b.height))
  u.log('MARKET_NATIVE_CONTROL name='..name..' x='..p.x..' y='..p.y..' x2='..q.x..' y2='..q.y..' visible='..tostring(b.visible))
 end
 u.log('MARKET_NATIVE_TOP window='..tostring(UIMgr:GetTopWindow())..' revision='..result.store.revision())
 local w=package.loaded.Activity2ShopWindow
 if w and UIMgr:IsWindowOpen(WinResConfig.Activity2ShopWindow.name) then
  local ui=assert(find(w.InitBtn,'uis',5));rect('MarketReturn',ui.Main.ReturnBtn)
  u.log('MARKET_NATIVE_LABEL text='..ui.Main.Time.WordTxt.text..' time='..ui.Main.Time.TimeTxt.text..' sections='..ui.Main.ItemList.numItems..' wheatCache='..ActorData.GetItemCount(21001002)..' goldCache='..ActorData.GetItemCount(21000003))
  local groups=w.GetShopGrid(70420002)
  for i=0,ui.Main.ItemList.numChildren-1 do
   local section=ui.Main.ItemList:GetChildAt(i);local list=section:GetChild('ItemList')
   for j=0,list.numChildren-1 do
    local row=list:GetChildAt(j);local g=groups[i+1] and groups[i+1][j+1]
    if g then rect('grid'..g.id,row);u.log('MARKET_NATIVE_GOOD grid='..g.id..' remaining='..row:GetChild('Item'):GetChild('ItemBtn'):GetChild('ItemNumber'):GetChild('NumberTxt').text) end
   end
  end
 end
 local c=package.loaded.ShopTokensTipsWindow
 if c and UIMgr:IsWindowOpen(WinResConfig.ShopTokensTipsWindow.name) then
  local ui=assert(find(c.InitBtn,'uis',5));local m=ui.Main.TokensTips.TokensTipsMain
  u.log('MARKET_NATIVE_CONFIRM name='..m.NameTxt.text..' quantity='..m.NumberStrip.ChoiceNumberTxt.text..' have='..m.HaveNumber.HaveNumberTxt.text)
  rect('BuySure',m.Buy.SureBtn);rect('AddOne',m.NumberStrip.AddBtn);rect('Max',m.NumberStrip.MaxBtn);rect('Min',m.NumberStrip.MinBtn)
 end
end
