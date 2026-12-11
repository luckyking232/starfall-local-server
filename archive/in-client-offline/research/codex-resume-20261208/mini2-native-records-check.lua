return function(result,u)
 local w=assert(package.loaded.Activity2MiniGameRecordWindow);local ui
 for i=1,debug.getinfo(w.InitBtn).nups do local n,v=debug.getupvalue(w.InitBtn,i);if n=='uis' then ui=v end end
 local list=assert(ui).Main.TipsList;assert(list.numItems==2)
 local texts={}
 for i=0,list.numChildren-1 do texts[#texts+1]=list:GetChildAt(i):GetChild('Tips'):GetChild('WordTxt').text end
 assert(texts[1]:find('788',1,true) and texts[2]:find('1237',1,true))
 local p=result.store.load();local s=p.historicalMiniGames['70060502']['70441002']
 assert(#s.records==2 and s.records[1].point==1237 and s.records[2].point==788)
 assert(u.count(p,21001002)==700 and u.count(p,21010102)==168)
 u.log('MINI_NATIVE_RECORDS actualListItems=2 descendingUI788Then1237=true persistedAppendOrder1237Then788=true no858Record=true wheat=700 material=168 revision='..result.store.revision())
end
