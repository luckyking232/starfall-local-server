return function(result,u)
 local o=assert(codexMini1Calibration);local base=CS.UnityEngine.Application.persistentDataPath
 local function write(s)local f=assert(io.open(base..'/offline_mini1_exit_ready.txt','w'));f:write(s);f:close()end
 write('ARMED')
 local function poll(left)
  local c=Activity1_MiniGameController
  if UIMgr:GetTopWindow()==WinResConfig.ActivityMiniGameWindow.name and not UIMgr:IsWindowOpen(WinResConfig.ActivityMiniGameCountdownWindow.name) and c.GetElapseTime()>0 and c.GetElapseTime()<5 and not c.IsPaused() then
   assert(o.raw()==o.baselineRaw and #o.requests==0)
   write('GAME_READY elapsed='..c.GetElapseTime());u.log('MINI1_EXIT_READY originalGame=true elapsed='..c.GetElapseTime())
   return
  end
  if left>1 then LeanTween.delayedCall(.1,function()poll(left-1)end) else write('TIMEOUT');u.log('MINI1_EXIT_READY timeout=true')end
 end
 poll(200)
end
