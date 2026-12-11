return function(result,u)
 assert(not codexMini1Lifecycle)
 local a={};codexMini1Lifecycle=a
 for _,name in ipairs({'ActivityMiniGameCountdownWindow','ActivityMiniGameSubmitWindow'}) do
  local w=assert(package.loaded[name]);local original=assert(w.OnClose)
  local function state(phase)
   u.log('MINI1_NATIVE_LIFECYCLE window='..name..' phase='..phase..' inList='..tostring(UIMgr:IsWindowInList(WinResConfig[name].name))..' isOpen='..tostring(UIMgr:IsWindowOpen(WinResConfig[name].name))..' getWindowNonNil='..tostring(UIMgr:GetWindow(WinResConfig[name].name)~=nil)..' top='..tostring(UIMgr:GetTopWindow()))
  end
  a[name]={window=w,original=original}
  w.OnClose=function(...)
   state('beforeLuaOnClose');local r=table.pack(original(...));state('afterLuaOnClose')
   LeanTween.delayedCall(.1,function()state('afterNativeClose')end)
   return table.unpack(r,1,r.n)
  end
 end
 u.log('MINI1_NATIVE_LIFECYCLE_ARMED countdownAndSubmitBeforeCreation=true noWindowTimingChanged=true')
end
