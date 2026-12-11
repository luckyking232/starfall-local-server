return function(result,u)
 local w=assert(package.loaded.ActivityMiniGameRecordWindow);local ui
 for i=1,debug.getinfo(w.InitBtn).nups do local n,v=debug.getupvalue(w.InitBtn,i);if n=='uis' then ui=v end end
 local list=assert(ui).Main.TipsList;assert(list.numItems==1)
 local row=list:GetChildAt(0):GetChild('Tips');assert(row:GetChild('WordTxt').text:find('780',1,true))
 local p=result.store.load();local s=p.historicalMiniGames['70060501']['70441001']
 assert(#s.records==1 and s.records[1].point==780 and s.records[1].counts[1]==25 and s.records[1].counts[2]==14 and s.records[1].counts[3]==8)
 assert(u.count(p,21001001)==400 and u.count(p,21010102)==158)
 u.log('MINI1_NATIVE_RECORDS actualListItems=1 originalScoreText780=true storedCounts=25,14,8 flowerToken=400 material=158 revision='..result.store.revision())
end
