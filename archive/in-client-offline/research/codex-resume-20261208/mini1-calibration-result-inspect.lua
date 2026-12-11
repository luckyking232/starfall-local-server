return function(result,u)
 local w=assert(package.loaded.ActivityMiniGameSubmitWindow)
 local function scan(fn,path,depth,seen)
  seen=seen or {};if depth==0 or seen[fn] then return end;seen[fn]=true
  for i=1,debug.getinfo(fn).nups do
   local n,v=debug.getupvalue(fn,i);u.log('MINI1_CAL_UPVALUE path='..path..' name='..n..' type='..type(v))
   if n=='uis' and type(v)=='table' then u.log('MINI1_CAL_RESULT_UI listCount='..tostring(v.Main.ItemList.numItems)..' text='..v.Main.NumberTxt.text) end
   if type(v)=='function' then scan(v,path..'.'..n,depth-1,seen) end
  end
 end
 scan(w.InitBtn,'InitBtn',3)
 u.log('MINI1_CAL_INSPECT_TOP window='..tostring(UIMgr:GetTopWindow())..' elapsed='..Activity1_MiniGameController.GetElapseTime()..' writes='..#codexMini1Calibration.requests)
end
