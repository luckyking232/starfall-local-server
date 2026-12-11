return function(result,u)
 assert(UIMgr:GetTopWindow()==WinResConfig.Activity2MiniGameMainWindow.name)
 local path=CS.UnityEngine.Application.persistentDataPath..'/StarfallOffline/historical-mini2-research/profile.json'
 local function raw()local f=assert(io.open(path,'r'));local s=f:read('a');f:close();return s end
 local before=raw();local rev=result.store.revision();local requests=#codexMiniObserver.records;local worlds=#codexGuardAudit
 local original=FloatTipsUtil.ShowWarnTips
 FloatTipsUtil.ShowWarnTips=function(text,...)
  FloatTipsUtil.ShowWarnTips=original
  local r=table.pack(original(text,...))
  if text=='已完成两次，后续规则待核对' then
   u.log('MINI_THIRD_ORIGINAL_WARNING observedExactOriginalReason=true text='..text)
   local function sample(left)
    local ok,err=pcall(function()
     if UIMgr:GetTopWindow()~=WinResConfig.Activity2MiniGameMainWindow.name then assert(left>1,'third blocked window did not return');LeanTween.delayedCall(.1,function()sample(left-1)end);return end
     assert(raw()==before and rev==result.store.revision() and requests==#codexMiniObserver.records and worlds==#codexGuardAudit)
     assert(not UIMgr:IsWindowOpen(WinResConfig.Activity2MiniGameWindow.name))
     u.log('MINI_THIRD_START_NATIVE status=OK reasonCapturedDuringOriginalClick=true mainRestored=true noNewWorld=true noRPC=true wholeProfileBytesUnchanged=true revision='..rev)
    end)
    if not ok then u.log('COMMAND_ERROR third-start-observer '..tostring(err)) end
   end
   LeanTween.delayedCall(.1,function()sample(100)end)
  else u.log('MINI_THIRD_OBSERVER unexpectedOtherWarn='..tostring(text)) end
  return table.unpack(r,1,r.n)
 end
 u.log('MINI_THIRD_ORIGINAL_WARNING_ARMED revision='..rev)
end
