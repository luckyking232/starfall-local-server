return function(offline)
  local path = CS.UnityEngine.Application.persistentDataPath
  local function log(value)
    local file = io.open(path .. "/offline_mail_live_report.txt", "a")
    if file then
      file:write(tostring(value) .. "\n")
      file:close()
    end
  end
  local ok, err = xpcall(function()
    local response = offline.mail.handlers.GetAllMailsReq({mailSeq = 0})
    log("store-revision=" .. tostring(offline.store.revision()))
    log("handler-count=" .. tostring(#response.mails) .. " mailSeq=" .. tostring(response.mailSeq))
    if response.mails[1] then
      log("mailUid=" .. tostring(response.mails[1].mailUid) .. " fetched=" .. tostring(response.mails[1].fetched))
      log("attachment=" .. tostring(response.mails[1].attachment))
    end
    log("login-open=" .. tostring(UIMgr:IsWindowOpen(WinResConfig.LoginWindow.name)))
    UIMgr:CloseWindow(WinResConfig.LoginWindow.name, true, true, false)
    UIUtil.ChangeLoginScreenEffectOut()
    log("login-closed")
    ld("Mail", function()
      log("mail-cache=" .. tostring(#MailData.mails))
      MailMgr.OpenMailWindow()
      log("mail-open-requested")
      LeanTween.delayedCall(2, function()
        log("mail-window-open=" .. tostring(UIMgr:IsWindowOpen(WinResConfig.MailWindow.name)))
        log("mail-cache-after-open=" .. tostring(#MailData.mails))
        log("probe-end")
      end)
    end)
  end, debug.traceback)
  log("status=" .. tostring(ok) .. " " .. tostring(err))
end
