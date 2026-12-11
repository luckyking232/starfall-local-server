return function(result,u)
 local base=CS.UnityEngine.Application.persistentDataPath
 local f=assert(io.open(base..'/offline_music_acceptance_profile.json','r'));local expected=require('OfflineJson').decode(f:read('a')).profile;f:close()
 local now=result.store.load();local found=0
 local function diff(a,b,path)
  if found>=12 then return end
  if type(a)~=type(b) then found=found+1;u.log('MUSIC_COLD_DIFF path='..path..' nowType='..type(a)..' expectedType='..type(b)..' now='..tostring(a)..' expected='..tostring(b));return end
  if type(a)~='table' then if a~=b then found=found+1;u.log('MUSIC_COLD_DIFF path='..path..' now='..tostring(a)..' expected='..tostring(b)) end;return end
  for k,v in pairs(a) do diff(v,b[k],path..'.'..tostring(k)..':'..type(k)) end
  for k,v in pairs(b) do if a[k]==nil then diff(nil,v,path..'.'..tostring(k)..':'..type(k)) end end
 end
 diff(now.cardList,expected.cardList,'cardList')
 local out=assert(io.open(base..'/offline_music_acceptance_current.json','w'))
 local source=assert(io.open(base..'/StarfallOffline/music-research/profile.json','r'));out:write(source:read('a'));out:close();source:close()
 u.log('MUSIC_COLD_DIFF_SUMMARY differencesLogged='..found..' revision='..result.store.revision())
end
