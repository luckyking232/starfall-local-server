return function(result,u)
 local o=assert(_G.codexMusicObserver);local base=CS.UnityEngine.Application.persistentDataPath
 local p=result.store.load();local d=p.storyData
 assert(#d.storyList==4 and #d.staredSoundLst==1 and d.staredSoundLst[1]==70160002)
 assert(#d.soundPlaylist==1 and d.soundPlaylist[1]==70160002)
 for _,k in ipairs({'actor','cards','items','badges','seals','cardInfos','storyEvents','gachaState','gachaInfo','historicalMiniGames','battle','scene','guides'}) do assert(u.eq(p[k],o.baseline[k]),'unrelated field changed '..k) end
 assert(u.eq(d.storyList,o.baseline.storyData.storyList))
 local saved={session=result.transactionSession,records=o.records,responses=o.responses}
 local f=assert(io.open(base..'/offline_music_acceptance_requests.json','w'));f:write(Json.encode(saved));f:close()
 local source=assert(io.open(base..'/StarfallOffline/music-research/profile.json','r'));local raw=source:read('a');source:close()
 local out=assert(io.open(base..'/offline_music_acceptance_profile.json','w'));out:write(raw);out:close()
 Net.Send=o.original;Net.LuaMsgDispatcher=o.dispatcher
 assert(debug.getinfo(Net.Send).source=='OfflineBootstrap')
 _G.codexMusicObserver=nil
 u.log('MUSIC_NATIVE_FINISHED records='..#saved.records..' revision='..result.store.revision()..' storiesUnchanged=true unrelatedBusinessFieldsEqualBaseline=true netObserversRestored=true favorites=70160002 playlist=70160002')
end
