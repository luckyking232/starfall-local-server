return function(result,u)
 assert(not codexMarketObserver)
 local base=CS.UnityEngine.Application.persistentDataPath
 local pb=require('pb');local original,dispatch,warn=Net.Send,Net.LuaMsgDispatcher,FloatTipsUtil.ShowWarnTips
 assert(debug.getinfo(original).source=='OfflineBootstrap')
 local entries
 for i=1,debug.getinfo(original).nups do local n,v=debug.getupvalue(original,i);if n=='historicalEntries' then entries=v end end
 assert(entries and #entries==3)
 local function raw()local f=assert(io.open(base..'/StarfallOffline/historical-mini2-research/profile.json','r'));local s=f:read('a');f:close();return s end
 local o={original=original,dispatcher=dispatch,warn=warn,records={},responses={},baseline=result.store.load()};codexMarketObserver=o
 FloatTipsUtil.ShowWarnTips=function(text,...)u.log('MARKET_NATIVE_WARN text='..tostring(text));return warn(text,...) end
 Net.LuaMsgDispatcher=function(cmd,packet,...)
  if Proto.MsgNameByID[cmd]=='ActivityStageShopBuyRsp' then
   local m=pb.decode('Msg',packet);local body=pb.decode('ActivityStageShopBuyRsp',m.body or '')
   local hex=(m.body or ''):gsub('.',function(c)return string.format('%02x',string.byte(c))end)
   o.responses[tostring(m.head.sequence)]={retCode=m.head.retCode,bodyHex=hex}
   local b={};for k,v in pairs(body.boughtItem or {})do b[#b+1]=tostring(k)..':'..v end;table.sort(b)
   u.log('MARKET_NATIVE_RSP sequence='..m.head.sequence..' retCode='..m.head.retCode..' bodyBytes='..#(m.body or '')..' rewardTuples='..#(body.rewards or {})..' completeBoughtItem='..table.concat(b,','))
  end
  return dispatch(cmd,packet,...)
 end
 Net.Send=function(name,msg,...)
  if name~='ActivityStageShopBuyReq' then return original(name,msg,...) end
  local context;for _,entry in ipairs(entries)do context=entry.capture(name,msg);if context then break end end
  if not context then u.log('MARKET_NATIVE_UNSCOPED');return original(name,msg,...) end
  local before=raw();local rev=result.store.revision();local returned=original(name,msg,...)
  local request=pb.decode('Msg',result.lastRequest);assert(request.head.cmd==Proto.MsgIdByName[name])
  local decoded=pb.decode(name,request.body);local seq=request.head.sequence
  local key='historicalMarket:historical-mini2-research:70060502:70420002:'..result.transactionSession..':'..seq
  local r={name=name,msg=decoded,head={sequence=seq},session=result.transactionSession};o.records[#o.records+1]=r
  local after=raw();local receipt=result.store.load().processed_transactions[key]
  if receipt then
   local replay=context.domain.handlers[name](decoded,{sequence=seq},context)
   assert(u.eq(replay,receipt.result.response) and raw()==after,'market direct replay changed receipt or profile');r.key=key
  else assert(before==after,'market refusal wrote profile') end
  u.log('MARKET_NATIVE_REQ sequence='..seq..' request='..Json.encode(decoded)..' beforeRev='..rev..' afterRev='..result.store.revision()..' changed='..tostring(before~=after)..' realReceipt='..tostring(receipt~=nil)..' immediateReplayZeroWrite='..tostring(receipt~=nil)..' wheat='..u.count(result.store.load(),21001002)..' gold='..u.count(result.store.load(),21000003))
  return returned
 end
 local p=result.store.load();assert(not p.historicalMarkets and u.count(p,21001002)==700)
 u.log('MARKET_NATIVE_BASELINE version=28457fd revision='..result.store.revision()..' session='..result.transactionSession..' actualEarnedWheat=700 gold='..u.count(p,21000003)..' material='..u.count(p,21010102)..' originalMini2Score='..p.historicalMiniGames['70060502']['70441002'].miniScore)
end
