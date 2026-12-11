return function(offline)
  local path = CS.UnityEngine.Application.persistentDataPath
  local function log(value)
    local file = io.open(path .. "/offline_mail_cache_report.txt", "a")
    if file then
      file:write(tostring(value) .. "\n")
      file:close()
    end
  end
  local ok, err = xpcall(function()
    local pb = require("pb")
    local response = offline.mail.handlers.GetAllMailsReq({mailSeq = 0})
    log("handler-count=" .. tostring(#response.mails))
    if response.mails[1] then
      local info = response.mails[1]
      log("handler-mail=" .. tostring(info.mailUid) .. " fetched=" .. tostring(info.fetched) .. " attachment=" .. tostring(info.attachment))
    end
    local decoded = pb.decode("GetAllMailsRsp", pb.encode("GetAllMailsRsp", response))
    log("decoded-count=" .. tostring(#decoded.mails))
    if decoded.mails[1] then
      log("decoded-mail=" .. tostring(decoded.mails[1].mailUid) .. " attachment=" .. tostring(decoded.mails[1].attachment))
    end
    ld("Mail", function()
      log("mail-data-type=" .. type(MailData) .. " manager-type=" .. type(MailMgr))
      local responseAfterLoad = offline.mail.handlers.GetAllMailsReq({mailSeq = 0})
      log("after-load-count=" .. tostring(#responseAfterLoad.mails) .. " cache=" .. tostring(#MailData.mails))
      local window = require("MailWindow")
      log("window-hook=" .. tostring(window._offlineMailAdapter) .. " cache=" .. tostring(#MailData.mails))
    end)
  end, debug.traceback)
  log("status=" .. tostring(ok) .. " " .. tostring(err))
end
