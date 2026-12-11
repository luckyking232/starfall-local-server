return function(result,u)
 assert(not codexMini1Calibration)
 local base=CS.UnityEngine.Application.persistentDataPath
 local function raw()local f=assert(io.open(base..'/StarfallOffline/mini1-ui-calibration/profile.json','r'));local s=f:read('a');f:close();return s end
 assert(UIMgr:GetTopWindow()==WinResConfig.ActivityMiniGameMainWindow.name)
 assert(not result.store.load().historicalMiniGames)
 local o={raw=raw,baselineRaw=raw(),revision=result.store.revision(),send=Net.Send,warn=FloatTipsUtil.ShowWarnTips,requests={},windows={}}
 assert(debug.getinfo(o.send).source=='OfflineBootstrap');codexMini1Calibration=o
 Net.Send=function(name,msg,...)
  if name=='ActivityPlayMiniGameReq' or name=='ActivityRewardMiniGameReq' or name=='ActivityStageTaskRewardReq' then
   o.requests[#o.requests+1]=name;u.log('MINI1_CAL_TRANSACTION_ATTEMPT name='..name)
  end
  return o.send(name,msg,...)
 end
 FloatTipsUtil.ShowWarnTips=function(text,...)
  u.log('MINI1_CAL_WARN text='..tostring(text));return o.warn(text,...)
 end
 for _,name in ipairs({'ActivityMiniGameCountdownWindow','ActivityMiniGameSubmitWindow','ActivityMiniGameWindow'})do
  local window=assert(package.loaded[name]);local close=window.OnClose;o.windows[name]={window=window,close=close}
  window.OnClose=function(...)
   local nativeName=WinResConfig[name].name
   u.log('MINI1_CAL_ONCLOSE class='..name..' frame='..CS.UnityEngine.Time.frameCount..' nativeLookup='..tostring(UIMgr:GetWindow(nativeName))..' isOpen='..tostring(UIMgr:IsWindowOpen(nativeName))..' top='..tostring(UIMgr:GetTopWindow()))
   return close(...)
  end
 end
 u.log('MINI1_CAL_BASELINE top='..UIMgr:GetTopWindow()..' revision='..o.revision..' noSubmittedLedger=true')
end
